defmodule SpaceNova.IndustrialInventory do
  @moduledoc """
  Transactional storage for industrial items. Internal server API only.
  No channel calls it. Provisioning nonpersonal storage, source authorization
  and physical access must be validated by their owning gameplay contexts
  before exposing these operations. Legacy ship inventory is untouched.
  """

  import Ecto.Query
  alias Core.Inventory.{Catalog, Container, CutterPower, Entry}
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.IndustrialInventory.{Grant, Stack, Storage}
  alias SpaceNova.Repo

  @kinds ~w(personal vehicle base industrial)

  def provision(user_id, kind, anchor, mass, volume)
      when is_integer(user_id) and user_id > 0 and kind in @kinds and is_binary(anchor) and
             is_integer(mass) and mass >= 0 and is_integer(volume) and volume >= 0 do
    if String.trim(anchor) == "" or (kind == "personal" and anchor != "personal") do
      {:error, :invalid_storage}
    else
      Repo.transaction(fn ->
        lock_account!(user_id)

        existing = Repo.get_by(Storage, user_id: user_id, kind: kind, anchor_id: anchor)

        case existing do
          nil ->
            Repo.insert!(%Storage{
              user_id: user_id,
              kind: kind,
              anchor_id: anchor,
              mass_limit_g: mass,
              volume_limit_ml: volume
            })

          %Storage{} = storage ->
            if storage.mass_limit_g == mass and storage.volume_limit_ml == volume,
              do: storage,
              else: Repo.rollback(:capacity_mismatch)
        end
      end)
    end
  end

  def provision(_, _, _, _, _), do: {:error, :invalid_storage}

  @doc """
  Read a storage row the caller has already been authorised to use.

  Base storage belongs to the claim owner, so a permitted visitor cannot be
  checked against `user_id` the way personal inventory is.
  """
  def contents(%Storage{} = storage), do: {:ok, load(storage)}

  def snapshot(user_id, inventory_id) do
    case Repo.get_by(Storage, id: inventory_id, user_id: user_id) do
      nil -> {:error, :storage_unavailable}
      storage -> {:ok, load(storage)}
    end
  end

  @doc "Read existing personal inventory without granting or provisioning items."
  def personal_snapshot(user_id) do
    case Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") do
      nil -> {:ok, %{inventory_id: nil, entries: []}}
      storage -> {:ok, %{inventory_id: storage.id, entries: load(storage).entries}}
    end
  end

  @doc "Grant a stack exactly once for an authoritative source key."
  def grant(user_id, inventory_id, item_id, quantity, source_key, opts \\ [])

  def grant(user_id, inventory_id, item_id, quantity, source_key, opts)
      when is_integer(user_id) and user_id > 0 and is_integer(inventory_id) and
             is_binary(item_id) and is_integer(quantity) and quantity > 0 and
             is_binary(source_key) and byte_size(source_key) > 0 do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = lock_storage!(user_id, inventory_id)

      case Repo.get_by(Grant, user_id: user_id, source_key: source_key) do
        %Grant{item_id: ^item_id, quantity: ^quantity} = receipt ->
          {:already_granted, receipt.entry_id}

        %Grant{} ->
          Repo.rollback(:source_key_conflict)

        nil ->
          entry = %Entry{id: Ecto.UUID.generate(), item_id: item_id, quantity: quantity}
          before = load(storage)
          after_grant = unwrap!(Container.add(before, entry, catalog))
          after_grant =
            if storage.kind == "personal" do
              unwrap!(Container.compact_materials(%{after_grant | entries: before.entries ++ [entry]}, catalog))
            else
              after_grant
            end

          persist!(storage, before, after_grant)
          # Historical receipt survives consumption or merging.
          receipt_id =
            if Enum.any?(after_grant.entries, &(&1.id == entry.id)) do
              entry.id
            else
              Enum.find(after_grant.entries, &(&1.item_id == item_id and
                &1.condition == entry.condition and is_nil(&1.slot))).id
            end

          Repo.insert!(%Grant{
            user_id: user_id,
            source_key: source_key,
            entry_id: receipt_id,
            item_id: item_id,
            quantity: quantity
          })

          {:granted, receipt_id}
      end
    end)
  end

  def grant(_, _, _, _, _, _), do: {:error, :invalid_grant}

  @doc "Latest durable receipt for each renewable groundside resource."
  def resource_receipts(user_id) do
    Repo.all(from g in Grant,
      where: g.user_id == ^user_id and
        (like(g.source_key, "groundside-gather-v1:%") or like(g.source_key, "groundside-gather-v2:%")),
      distinct: fragment("split_part(?, ':', 2)", g.source_key),
      order_by: [desc: g.id])
    |> Map.new(fn g -> {Enum.at(String.split(g.source_key, ":"), 1), g} end)
  end

  def resource_generation(nil), do: 0
  def resource_generation(%Grant{id: id}), do: id

  def resource_ready?(nil, _now, _cooldown), do: true
  def resource_ready?(%Grant{inserted_at: at}, now, cooldown),
    do: DateTime.diff(now, at, :millisecond) >= cooldown * 1000

  @doc "Harvest a specific observed generation; retries never harvest its replacement."
  def gather_renewable(user_id, inventory_id, node_id, item_id, quantity, generation, now, cooldown)
      when is_integer(generation) and generation >= 0 do
    source = "groundside-gather-v2:" <> node_id <> ":" <> Integer.to_string(generation)
    Repo.transaction(fn ->
      lock_account!(user_id)
      case Repo.get_by(Grant, user_id: user_id, source_key: source) do
        %Grant{item_id: ^item_id, quantity: ^quantity} = receipt ->
          {:already_granted, receipt.entry_id}
        %Grant{} -> Repo.rollback(:source_key_conflict)
        nil ->
          latest = Map.get(resource_receipts(user_id), node_id)
          unless resource_generation(latest) == generation,
            do: Repo.rollback(:stale_resource_generation)
          unless resource_ready?(latest, now, cooldown),
            do: Repo.rollback(:resource_regenerating)
          unwrap!(grant(user_id, inventory_id, item_id, quantity, source))
      end
    end)
  end

  @doc "Settle a completed cutter cycle and its energy spend under the same account lock."
  def mine_renewable(user_id, node, generation, pack_id, now, cooldown, slot, cutter_id) do
    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
        Repo.rollback(:cutter_required)
      storage = lock_storage!(user_id, storage.id)
      entries = load(storage).entries
      pack = unwrap!(CutterPower.ready(entries, slot))
      unless match?(%Entry{id: ^cutter_id}, CutterPower.cutter(entries, slot)),
        do: Repo.rollback(:cutter_changed)
      unless pack.id == pack_id, do: Repo.rollback(:power_pack_changed)

      {status, entry_id} = unwrap!(gather_renewable(user_id, storage.id, node.id, node.item_id,
        node.quantity, generation, now, cooldown))
      if status == :granted do
        Repo.get!(Stack, pack.id)
        |> Ecto.Changeset.change(charge_j: CutterPower.charge(pack) - CutterPower.cost())
        |> Repo.update!()
        record_practice!(user_id, :mining)
      end
      {status, entry_id}
    end)
  end

  @doc "Recharge the equipped pack at an authorized settlement charging location."
  def recharge_pack(user_id) do
    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
        Repo.rollback(:power_pack_required)
      storage = lock_storage!(user_id, storage.id)
      pack = CutterPower.equipped_pack(load(storage).entries) || Repo.rollback(:power_pack_required)
      Repo.get!(Stack, pack.id)
      |> Ecto.Changeset.change(charge_j: CutterPower.capacity())
      |> Repo.update!()
      %{charge_j: CutterPower.capacity(), capacity_j: CutterPower.capacity()}
    end)
  end

  def compact_personal(user_id) do
    Repo.transaction(fn ->
      lock_account!(user_id)
      case Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") do
        nil -> :compacted
        storage ->
          storage = lock_storage!(user_id, storage.id)
          before = load(storage)
          updated = unwrap!(Container.compact_materials(before, Catalog.all()))
          persist!(storage, before, updated)
          :compacted
      end
    end)
  end

  @doc "Settle one hand recipe and its replay receipt under the same account lock."
  def craft_personal(user_id, recipe_id, request_key)
      when is_integer(user_id) and is_binary(recipe_id) and is_binary(request_key) and
           byte_size(request_key) in 1..64 do
    catalog = Catalog.all()
    source = "personal-craft-v1:" <> request_key

    Repo.transaction(fn ->
      lock_account!(user_id)
      case Repo.get_by(Grant, user_id: user_id, source_key: source) do
        %Grant{item_id: ^recipe_id, quantity: 1} = receipt ->
          {:already_crafted, receipt.entry_id}
        %Grant{} -> Repo.rollback(:request_key_conflict)
        nil ->
          storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
            Repo.rollback(:insufficient_materials)
          storage = lock_storage!(user_id, storage.id)
          before = load(storage)
          id = Ecto.UUID.generate()
          updated = unwrap!(Core.Inventory.PersonalCraft.craft(before, recipe_id, id, catalog))
          persist!(storage, before, updated)
          # Material craft outputs can merge into an existing stack. Record
          # the actual surviving stack ID, not the discarded candidate UUID.
          receipt_id =
            if Enum.any?(updated.entries, &(&1.id == id)) do
              id
            else
              old_quantities = Map.new(before.entries, &{&1.id, &1.quantity})
              Enum.find(updated.entries, &(&1.item_id == recipe_id and is_nil(&1.slot) and
                &1.condition == 10_000 and &1.quantity > Map.get(old_quantities, &1.id, 0))).id
            end

          Repo.insert!(%Grant{user_id: user_id, source_key: source, entry_id: receipt_id,
            item_id: recipe_id, quantity: 1})
          case recipe_id do
            "basic_polymer" -> record_practice!(user_id, :chemistry)
            "basic_power_pack" -> record_practice!(user_id, :energy_systems)
            "basic_cutter" -> record_practice!(user_id, :mechanical_engineering)
            _ -> :ok
          end
          {:crafted, receipt_id}
      end
    end)
  end

  def craft_personal(_, _, _), do: {:error, :invalid_craft_request}

  @doc "Perform one material-backed, server-authored portable bench experiment."
  def starter_research(%{user_id: user_id} = facts, id, requested_stage) when is_integer(user_id) do
    alias Core.Technology.StarterResearch
    alias SpaceNova.Research
    alias SpaceNova.World.SurfaceResearch

    Repo.transaction(fn ->
      lock_account!(user_id)
      plan = case StarterResearch.plan(id) do
        {:ok, plan} -> plan
        :error -> Repo.rollback(:unknown_technology)
      end
      action = unwrap!(StarterResearch.step(id, requested_stage))
      storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
        Repo.rollback(:basic_research_bench_required)
      storage = lock_storage!(user_id, storage.id)
      before = load(storage)
      row = SurfaceResearch.trial(user_id, id)
      stage = SurfaceResearch.stage(row)
      kit = SurfaceResearch.bench(before.entries, if(row && stage != "acquired", do: row.facility_id, else: nil))
      {anchor, position} =
        case SurfaceResearch.anchor(facts, kit) do
          {:ok, anchor, position} -> {anchor, position}
          {:error, reason} -> Repo.rollback(reason)
        end

      cond do
        stage == "acquired" ->
          %{technology_id: id, stage: stage, already_recorded: true}

        requested_stage == "start" and row != nil and row.facility_id == anchor.id ->
          %{technology_id: id, stage: stage, already_recorded: true}

        requested_stage != stage ->
          with {:ok, event} <- StarterResearch.event(requested_stage),
               true <- row != nil and (row.trial_proofs || %{})[Atom.to_string(event)] ==
                 SurfaceResearch.proof(id, requested_stage, anchor.id) do
            %{technology_id: id, stage: stage, already_recorded: true}
          else
            _ -> Repo.rollback(:unexpected_research_stage)
          end

        true ->
          after_work = unwrap!(Container.consume_materials(before, action.materials, Catalog.all()))
          persist!(storage, before, after_work)

          next =
            if requested_stage == "start" do
              # Evidence attaches to actual work: the kit contains the
              # workshop reference; the granite sample is consumed above.
              unwrap!(Research.record_evidence(user_id, plan.evidence, anchor.id))
              unwrap!(Research.start_trial(user_id, id, anchor, position))
              "analysis"
            else
              {:ok, event} = StarterResearch.event(requested_stage)
              proof = SurfaceResearch.proof(id, requested_stage, anchor.id)
              {_, next} = unwrap!(Research.record_trial_result(user_id, id, event, proof, anchor, position))
              if next == "acquired", do: record_practice!(user_id, plan.discipline)
              next
            end
          %{technology_id: id, stage: next, already_recorded: false}
      end
    end)
  end
  def starter_research(_, _, _), do: {:error, :invalid_research_step}

  @doc "Move items between storage owned by the same pilot."
  def transfer(user_id, from_id, to_id, entry_id, quantity, opts \\ [])

  def transfer(user_id, from_id, to_id, entry_id, quantity, opts)
      when is_integer(user_id) and user_id > 0 and is_integer(from_id) and
             is_integer(to_id) and from_id != to_id and is_binary(entry_id) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)

      rows =
        [from_id, to_id]
        |> Enum.sort()
        |> Map.new(fn id -> {id, lock_storage!(user_id, id)} end)

      source = load(rows[from_id])
      destination = load(rows[to_id])

      case Container.transfer(source, destination, entry_id, quantity, Ecto.UUID.generate(), catalog) do
        {:ok, next_source, next_destination} ->
          # Remove the original before inserting a whole-stack move with the
          # same instance ID. Both operations are covered by the transaction.
          persist!(rows[from_id], source, next_source)
          persist!(rows[to_id], destination, next_destination)
          :transferred

        {:error, reason} ->
          Repo.rollback(reason)
      end
    end)
  end

  def transfer(_, _, _, _, _, _), do: {:error, :invalid_transfer}

  def equip(user_id, inventory_id, entry_id, opts \\ []),
    do: change_slot(user_id, inventory_id, entry_id, :equip, opts)

  def unequip(user_id, inventory_id, entry_id, opts \\ []),
    do: change_slot(user_id, inventory_id, entry_id, :unequip, opts)

  defp change_slot(user_id, inventory_id, entry_id, action, opts) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = lock_storage!(user_id, inventory_id)
      if storage.kind != "personal", do: Repo.rollback(:not_personal_inventory)
      before = load(storage)

      updated =
        case action do
          :equip -> unwrap!(Container.equip(before, entry_id, catalog, Keyword.get(opts, :slot)))
          :unequip -> unwrap!(Container.unequip(before, entry_id, catalog))
        end

      persist!(storage, before, updated)
      updated
    end)
  end

  @doc """
  Settle one previously queued production job atomically with its inputs and
  outputs. Only trusted world code may supply physical facts. No job can
  consume materials or grant output on a replay.
  """
  def settle_production(user_id, job_id, recipe, anchor, facts, opts \\ []) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)

      job =
        Repo.one(
          from j in SpaceNova.IndustrialInventory.ProductionJob,
            where: j.user_id == ^user_id and j.id == ^job_id,
            lock: "FOR UPDATE"
        ) || Repo.rollback(:job_unavailable)

      if job.recipe_id != recipe.id or job.facility_id != anchor.id or
           job.recipe_revision != recipe_revision(recipe) do
        Repo.rollback(:job_definition_changed)
      end

      case job.status do
        "settled" ->
          {:already_settled, job}

        "queued" ->
          verify_machine!(recipe, anchor, facts)

          rows =
            [job.input_id, job.output_id]
            |> Enum.sort()
            |> Map.new(fn id -> {id, lock_storage!(user_id, id)} end)

          input = load(rows[job.input_id])
          output = load(rows[job.output_id])
          knowledge = SpaceNova.Research.knowledge(user_id)

          holder =
            Core.Capability.Holder.new(
              technologies: knowledge.researched,
              skills: knowledge.skills,
              facilities: [anchor.kind]
            )

          case Core.Industry.Recipe.settle(recipe, input, output, holder, catalog, fn ->
                 Ecto.UUID.generate()
               end) do
            {:ok, next_input, next_output} ->
              persist!(rows[job.input_id], input, next_input)
              persist!(rows[job.output_id], output, next_output)

              previous_ids = MapSet.new(output.entries, & &1.id)

              produced =
                next_output.entries
                |> Enum.reject(&MapSet.member?(previous_ids, &1.id))
                |> Enum.map(&%{"id" => &1.id, "item_id" => &1.item_id, "quantity" => &1.quantity})

              settled =
                job
                |> Ecto.Changeset.change(%{
                  status: "settled",
                  result: %{"produced" => produced},
                  settled_at: DateTime.utc_now()
                })
                |> Repo.update!()

              {:settled, settled}

            {:error, reason} ->
              Repo.rollback(reason)
          end

        _ ->
          Repo.rollback(:job_not_queued)
      end
    end)
  end

  @doc """
  Queue one batch with a stable server-generated request key. Queuing does not
  reserve or consume inputs: cancellation is lossless; settlement rechecks
  stock and current access. This is not a timed/offline crafting policy.
  """
  def queue_production(user_id, input_id, output_id, recipe, anchor, facts, request_key, opts \\ [])

  def queue_production(user_id, input_id, output_id, recipe, anchor, facts, request_key, opts)
      when is_integer(user_id) and user_id > 0 and is_integer(input_id) and
             is_integer(output_id) and input_id != output_id and is_binary(request_key) and
             byte_size(request_key) > 0 do
    catalog = Keyword.get(opts, :catalog, Catalog.all())
    alias SpaceNova.IndustrialInventory.ProductionJob

    Repo.transaction(fn ->
      lock_account!(user_id)
      if Core.Industry.Recipe.validate(recipe, catalog) != :ok, do: Repo.rollback(:invalid_recipe)
      verify_machine!(recipe, anchor, facts)

      Enum.each(Enum.sort([input_id, output_id]), &lock_storage!(user_id, &1))
      revision = recipe_revision(recipe)

      case Repo.get_by(ProductionJob, user_id: user_id, request_key: request_key) do
        %ProductionJob{input_id: ^input_id, output_id: ^output_id,
                       recipe_revision: ^revision} = job ->
          if job.facility_id == anchor.id and job.recipe_id == recipe.id,
            do: job,
            else: Repo.rollback(:request_key_conflict)

        %ProductionJob{} ->
          Repo.rollback(:request_key_conflict)

        nil ->
          Repo.insert!(%ProductionJob{
            user_id: user_id,
            input_id: input_id,
            output_id: output_id,
            recipe_id: recipe.id,
            recipe_revision: revision,
            facility_id: anchor.id,
            request_key: request_key,
            status: "queued"
          })
      end
    end)
  end

  def queue_production(_, _, _, _, _, _, _, _), do: {:error, :invalid_job}

  def cancel_production(user_id, job_id) do
    Repo.transaction(fn ->
      lock_account!(user_id)

      job =
        Repo.one(
          from j in SpaceNova.IndustrialInventory.ProductionJob,
            where: j.user_id == ^user_id and j.id == ^job_id,
            lock: "FOR UPDATE"
        ) || Repo.rollback(:job_unavailable)

      case job.status do
        "queued" -> job |> Ecto.Changeset.change(status: "cancelled") |> Repo.update!()
        "cancelled" -> job
        _ -> Repo.rollback(:job_already_settled)
      end
    end)
  end

  @doc """
  Internal placement settlement only. The owning world must supply a live,
  serialized pilot snapshot, permission decision and server-approved item to
  asset binding. Never call directly from a channel with client-supplied facts.
  No default item definition, territorial entitlement or movement hook exists.
  """
  def place_equipment(user_id, inventory_id, entry_id, request_key, proposal, facts, binding)
      when is_integer(user_id) and user_id > 0 and is_integer(inventory_id) and
             is_binary(entry_id) and is_binary(request_key) and
             byte_size(request_key) in 1..128 and is_map(proposal) and is_map(facts) do
    alias SpaceNova.World.{EquipmentAsset, PlacedEquipment}
    alias Core.World.{CompiledSurface, EquipmentPlacement, EquipmentCollision}

    Repo.transaction(fn ->
      lock_account!(user_id)

      # Serialize all placement writers across pilots and server processes.
      # A single global lock is deliberately conservative for this first slice.
      Ecto.Adapters.SQL.query!(Repo, "SELECT pg_advisory_xact_lock($1::bigint)", [6_031_251_401])

      with {:ok, %{item_id: item_id, key: key, revision: revision, root: root}} <-
             approved_placement_binding(binding),
           {:ok, asset} <- EquipmentAsset.load(root, key, revision),
           :ok <- verify_placement_digests(binding, asset) do
        case Repo.get_by(PlacedEquipment, user_id: user_id, request_key: request_key) do
          %PlacedEquipment{} = placed ->
            if placed.inventory_id == inventory_id and placed.source_entry_id == entry_id and
                 placed.item_id == item_id and placed.asset_key == key and
                 placed.asset_revision == revision and
                 placed.model_sha256 == asset.manifest["glb_sha256"] and
                 placed.manifest_sha256 == asset.manifest_sha256 and
                 placed.x == proposal[:x] and placed.z == proposal[:z] and
                 placed.yaw == proposal[:yaw] do
              {:already_placed, placed}
            else
              Repo.rollback(:request_key_conflict)
            end

          nil ->
            unless facts[:user_id] == user_id and facts[:connected] == true and
                     facts[:ground_supported] == true and facts[:placement_allowed] == true and
                     facts[:region_id] == "sol:surface:earth:arrival_site" and
                     is_binary(facts[:surface_revision]) and is_list(facts[:occupied_bounds]) do
              Repo.rollback(:placement_not_authorized)
            end

            terrain = unwrap!(CompiledSurface.equipment_candidate(facts.surface_revision))
            storage = lock_storage!(user_id, inventory_id)
            if storage.kind != "personal", do: Repo.rollback(:not_personal_inventory)
            before = load(storage)
            catalog = Catalog.all()
            if Container.validate(before, catalog) != :ok, do: Repo.rollback(:invalid_inventory)

            entry = Enum.find(before.entries, &(&1.id == entry_id))

            unless match?(%Entry{item_id: ^item_id, slot: nil}, entry) and entry.condition > 0 do
              Repo.rollback(:item_unavailable)
            end

            region = facts.region_id
            limit = EquipmentCollision.limit()
            rows = Repo.all(from p in PlacedEquipment, where: p.region_id == ^region, limit: ^limit)
            if length(rows) >= limit, do: Repo.rollback(:equipment_collision_capacity)

            # Never ignore previously placed objects when the terrain revision changes.
            if Enum.any?(rows, &(&1.surface_revision != facts.surface_revision)) do
              Repo.rollback(:placement_revision_mismatch)
            end

            existing =
              Enum.map(rows, fn p ->
                %{
                  min_x: p.bounds["min_x"], max_x: p.bounds["max_x"],
                  min_z: p.bounds["min_z"], max_z: p.bounds["max_z"]
                }
              end) ++ facts.occupied_bounds ++ EquipmentCollision.protected_bounds()

            pose = unwrap!(EquipmentPlacement.validate(asset.manifest, proposal, facts[:pilot], existing, terrain))

            if CompiledSurface.current() == nil or CompiledSurface.id() != facts.surface_revision,
              do: Repo.rollback(:placement_revision_mismatch)

            entries =
              if entry.quantity == 1 do
                Enum.reject(before.entries, &(&1.id == entry_id))
              else
                Enum.map(before.entries, fn e ->
                  if e.id == entry_id, do: %{e | quantity: e.quantity - 1}, else: e
                end)
              end

            persist!(storage, before, %{before | entries: entries})

            placed = Repo.insert!(%PlacedEquipment{
              user_id: user_id, inventory_id: inventory_id, source_entry_id: entry_id,
              request_key: request_key, item_id: item_id, condition: entry.condition,
              asset_key: key, asset_revision: revision, model_sha256: asset.manifest["glb_sha256"],
              manifest_sha256: asset.manifest_sha256,
              region_id: region, surface_revision: facts.surface_revision,
              x: pose.x * 1.0, y: pose.y * 1.0, z: pose.z * 1.0, yaw: pose.yaw * 1.0,
              bounds: Map.new(pose.bounds, fn {k, v} -> {Atom.to_string(k), v} end),
              interaction: Map.new(pose.interaction, fn {k, v} -> {Atom.to_string(k), v} end)
            })

            {:placed, placed}
        end
      else
        {:error, reason} -> Repo.rollback(reason)
      end
    end)
  end

  def place_equipment(_, _, _, _, _, _, _), do: {:error, :invalid_placement_request}

  @doc "Commission a starter territorial claim using a live authenticated map callback."
  def claim_territory(user_id, entry_id, request_key, proposal, facts)
      when is_integer(user_id) and is_binary(entry_id) and is_binary(request_key) and
             byte_size(request_key) in 1..128 and is_map(proposal) and is_map(facts) do
    alias SpaceNova.World.{TerritorialClaim, EquipmentRestoration, SurfaceGathering}
    alias Core.World.{CompiledSurface, EquipmentCollision}

    result = Repo.transaction(fn ->
      lock_account!(user_id)
      Ecto.Adapters.SQL.query!(Repo, "SELECT pg_advisory_xact_lock($1::bigint)", [6_031_251_401])
      unless facts[:user_id] == user_id and SurfaceGathering.crafting_available?(facts),
        do: Repo.rollback(:placement_not_authorized)

      region = facts.region_id
      revision = facts.surface_revision
      case Repo.get_by(TerritorialClaim, user_id: user_id, request_key: request_key) do
        %TerritorialClaim{} = claim ->
          unless claim.source_entry_id == entry_id and claim.region_id == region and
                   claim.surface_revision == revision and claim.x == proposal[:x] and
                   claim.z == proposal[:z] and claim.yaw == proposal[:yaw],
            do: Repo.rollback(:request_key_conflict)
          {claim, unwrap!(EquipmentRestoration.candidate(region, revision))}
        nil ->
          storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal")
          if is_nil(storage), do: Repo.rollback(:storage_unavailable)
          storage = lock_storage!(user_id, storage.id)
          before = load(storage)
          if Container.validate(before, Catalog.all()) != :ok, do: Repo.rollback(:invalid_inventory)
          entry = Enum.find(before.entries, &(&1.id == entry_id))
          unless match?(%Entry{item_id: "territorial_claim", slot: nil, quantity: 1}, entry) and entry.condition > 0,
            do: Repo.rollback(:item_unavailable)
          equipment = unwrap!(EquipmentRestoration.candidate(region, revision))
          if length(equipment) >= EquipmentCollision.limit(), do: Repo.rollback(:equipment_collision_capacity)
          pose = unwrap!(TerritorialClaim.candidate(facts, proposal, TerritorialClaim.rows(region), equipment))
          claim = Repo.insert!(%TerritorialClaim{user_id: user_id, source_entry_id: entry_id,
            request_key: request_key, region_id: region, surface_revision: revision,
            x: pose.x * 1.0, y: pose.y * 1.0, z: pose.z * 1.0, yaw: pose.yaw * 1.0})
          rows = unwrap!(EquipmentRestoration.candidate(region, revision))
          # Validate the full candidate snapshot before consuming the kit.
          _ = unwrap!(CompiledSurface.prepare_equipment(revision, rows))
          persist!(storage, before, %{before | entries: Enum.reject(before.entries, &(&1.id == entry_id))})
          {claim, rows}
      end
    end)

    with {:ok, {claim, rows}} <- result,
         :ok <- CompiledSurface.restore_equipment(claim.surface_revision, rows),
         {:ok, descriptor} <- TerritorialClaim.descriptor(claim, claim.surface_revision) do
      {:ok, Map.put(descriptor, :owned, true)}
    end
  end

  def claim_territory(_, _, _, _, _), do: {:error, :invalid_placement_request}

  @doc "Settle one connected grid cell below an owned claim, with an atomic material debit."
  def build_claim_foundation(user_id, claim_id, slot, request_key, proposal, facts),
    do: build_claim_piece(user_id, claim_id, slot, request_key, "granite_foundation", proposal, facts)

  def build_claim_piece(user_id, claim_id, slot, request_key, id, proposal, facts)
      when is_integer(user_id) and is_binary(claim_id) and slot in ["primary", "secondary"] and
           is_binary(request_key) and byte_size(request_key) in 1..128 and is_map(proposal) and is_map(facts) do
    alias SpaceNova.World.{TerritorialClaim, EquipmentRestoration, SurfaceEquipment, SurfaceGathering}
    alias Core.World.{ClaimFoundation, CompiledSurface}

    result = Repo.transaction(fn ->
      lock_account!(user_id)
      Ecto.Adapters.SQL.query!(Repo, "SELECT pg_advisory_xact_lock($1::bigint)", [6_031_251_401])
      unless facts[:user_id] == user_id and SurfaceGathering.crafting_available?(facts),
        do: Repo.rollback(:placement_not_authorized)
      claim = unwrap!(TerritorialClaim.owned(user_id, facts.region_id, facts.surface_revision))
      unless claim.id == claim_id, do: Repo.rollback(:claim_foundation_snap_required)
      blueprint = unwrap!(Core.World.ConstructionBlueprints.fetch(id))
      base = blueprint.socket == "foundation"
      cell = unwrap!(ClaimFoundation.cell(if(base, do: proposal, else: Map.put(proposal, :yaw, 0.0)), claim))
      if Repo.get_by(Grant, user_id: user_id, source_key: retired_foundation_key(claim.id, request_key)),
        do: Repo.rollback(:foundation_request_retired)
      previous = Enum.find_value(claim.pieces, fn {_, r} -> if r["key"] == request_key, do: r end)
      receipt = if base, do: ClaimFoundation.receipt(claim, cell)
      cond do
        previous != nil ->
          unless Map.get(previous, "level", 0) == Map.get(proposal, :level, 0) and previous["id"] == id and {previous["i"], previous["j"]} == cell and
                   is_number(proposal[:yaw]) and abs(proposal.yaw) <= :math.pi() and
                   abs(:math.cos(proposal.yaw - previous["q"] * :math.pi()/2) - 1) < 1.0e-9,
            do: Repo.rollback(:request_key_conflict)
          {claim, unwrap!(EquipmentRestoration.candidate(facts.region_id, facts.surface_revision))}
        receipt != nil ->
          unless receipt == request_key, do: Repo.rollback(:foundation_already_built)
          {claim, unwrap!(EquipmentRestoration.candidate(facts.region_id, facts.surface_revision))}
        true ->
          if Enum.any?(ClaimFoundation.built_cells(claim), &(ClaimFoundation.receipt(claim, &1) == request_key)),
            do: Repo.rollback(:request_key_conflict)
          storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
            Repo.rollback(:insufficient_materials)
          storage = lock_storage!(user_id, storage.id)
          before = load(storage)
          descriptor = unwrap!(SurfaceEquipment.construction_project(user_id, id, slot, facts, proposal))
          unless descriptor.status in ["claim_foundation", "claim_piece"] and descriptor.claim_id == claim_id and descriptor.can_confirm,
            do: Repo.rollback(:insufficient_materials)
          after_build = unwrap!(Container.consume_materials(before, %{"granite" => descriptor.granite_cost}, Catalog.all()))
          attrs = if base do
            count = round(descriptor.pose.foundation.thickness_m / ClaimFoundation.thickness())
            record = if count == 1, do: request_key, else: %{"key" => request_key, "blocks" => count}
            if cell == {0, 0},
              do: %{foundation_top_y: descriptor.pose.foundation.top_y, foundation_request_key: request_key},
              else: %{foundation_tiles: Map.put(claim.foundation_tiles, ClaimFoundation.key(cell), record)}
          else
            k = Core.World.ClaimPiece.key(cell, descriptor.pose.socket, descriptor.pose.level)
            %{pieces: Map.put(claim.pieces, k, Map.put(descriptor.record, "key", request_key))}
          end
          updated = claim |> Ecto.Changeset.change(attrs) |> Repo.update!()
          provision_container!(user_id, blueprint, Map.get(descriptor, :record))
          rows = unwrap!(EquipmentRestoration.candidate(facts.region_id, facts.surface_revision))
          _ = unwrap!(CompiledSurface.prepare_equipment(facts.surface_revision, rows))
          persist!(storage, before, after_build)
          {updated, rows}
      end
    end)

    with {:ok, {claim, rows}} <- result,
         :ok <- CompiledSurface.restore_equipment(claim.surface_revision, rows),
         {:ok, descriptor} <- TerritorialClaim.descriptor(claim, claim.surface_revision) do
      {:ok, Map.put(descriptor, :owned, true)}
    end
  end
  def build_claim_piece(_, _, _, _, _, _, _), do: {:error, :invalid_placement_request}

  @doc "Set an owned doorway to the requested state under the same lock as construction."
  def set_claim_door(user_id, claim_id, cell, socket, open, facts) when is_boolean(open) do
    alias SpaceNova.World.{TerritorialClaim, EquipmentRestoration, SurfaceEquipment, SurfaceGathering}
    alias Core.World.CompiledSurface

    result = Repo.transaction(fn ->
      lock_account!(user_id)
      Ecto.Adapters.SQL.query!(Repo, "SELECT pg_advisory_xact_lock($1::bigint)", [6_031_251_401])
      unless facts[:user_id] == user_id and SurfaceGathering.crafting_available?(facts),
        do: Repo.rollback(:placement_not_authorized)
      claim = unwrap!(TerritorialClaim.owned(user_id, facts.region_id, facts.surface_revision))
      unless claim.id == claim_id, do: Repo.rollback(:invalid_door)
      pieces = unwrap!(SurfaceEquipment.door_pieces(claim, cell, socket, open, facts))
      claim |> Ecto.Changeset.change(%{pieces: pieces}) |> Repo.update!()
      rows = unwrap!(EquipmentRestoration.candidate(facts.region_id, facts.surface_revision))
      _ = unwrap!(CompiledSurface.prepare_equipment(facts.surface_revision, rows))
      rows
    end)

    with {:ok, rows} <- result,
         :ok <- CompiledSurface.restore_equipment(facts.surface_revision, rows) do
      {:ok, %{open: open}}
    end
  end

  @doc "Remove one currently approved owned piece and recover its materials atomically."
  def demolish_claim_piece(user_id, claim_id, slot, kind, cell, token, facts)
      when is_integer(user_id) and is_binary(claim_id) and slot in ["primary", "secondary"] and
           is_binary(kind) and byte_size(kind) in 1..16 and is_binary(token) and byte_size(token) == 64 do
    alias SpaceNova.World.{TerritorialClaim, EquipmentRestoration, SurfaceEquipment}
    alias Core.World.{ClaimFoundation, CompiledSurface}

    result = Repo.transaction(fn ->
      lock_account!(user_id)
      Ecto.Adapters.SQL.query!(Repo, "SELECT pg_advisory_xact_lock($1::bigint)", [6_031_251_401])
      target = unwrap!(SurfaceEquipment.demolition_preview(user_id, claim_id, slot, kind, cell, facts))
      unless target.token == token, do: Repo.rollback(:demolition_target_changed)
      claim = unwrap!(TerritorialClaim.owned(user_id, facts.region_id, facts.surface_revision))
      storage = Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") ||
        Repo.rollback(:storage_unavailable)
      storage = lock_storage!(user_id, storage.id)
      before = load(storage)
      entry = %Entry{id: Ecto.UUID.generate(), item_id: target.item_id, quantity: target.quantity}
      recovered = unwrap!(Container.add(before, entry, Catalog.all()))
      recovered = unwrap!(Container.compact_materials(recovered, Catalog.all()))

      # Retire the old build key permanently. A delayed/replayed build must
      # not silently spend the recovered materials to recreate this slab.
      if kind != "claim" do
        receipt = if kind == "foundation", do: ClaimFoundation.receipt(claim, cell),
          else: Map.fetch!(claim.pieces, Core.World.ClaimPiece.key(cell, kind, Map.get(facts, :level, 0)))["key"]
        source = retired_foundation_key(claim.id, receipt)
        credited = Enum.find(recovered.entries, &(&1.id == entry.id)) ||
          Enum.find(recovered.entries, &(&1.item_id == entry.item_id and &1.condition == entry.condition and is_nil(&1.slot)))
        Repo.insert!(%Grant{user_id: user_id, source_key: source, entry_id: credited.id,
          item_id: target.item_id, quantity: target.quantity})
      end

      case {kind, cell} do
        {"claim", {0, 0}} -> Repo.delete!(claim)
        {"foundation", {0, 0}} ->
          claim |> Ecto.Changeset.change(%{foundation_top_y: nil, foundation_request_key: nil}) |> Repo.update!()
        {"foundation", _} ->
          claim |> Ecto.Changeset.change(%{foundation_tiles: Map.delete(claim.foundation_tiles, ClaimFoundation.key(cell))})
          |> Repo.update!()
        _ ->
          pieces = Map.delete(claim.pieces, Core.World.ClaimPiece.key(cell, kind, Map.get(facts, :level, 0)))
          claim |> Ecto.Changeset.change(%{pieces: pieces}) |> Repo.update!()
      end

      rows = unwrap!(EquipmentRestoration.candidate(facts.region_id, facts.surface_revision))
      _ = unwrap!(CompiledSurface.prepare_equipment(facts.surface_revision, rows))
      persist!(storage, before, recovered)
      {rows, %{claim_id: claim_id, kind: kind, item_id: target.item_id, quantity: target.quantity}}
    end)

    with {:ok, {rows, receipt}} <- result,
         :ok <- CompiledSurface.restore_equipment(facts.surface_revision, rows) do
      {:ok, receipt}
    end
  end
  def demolish_claim_piece(_, _, _, _, _, _, _), do: {:error, :invalid_demolition_target}

  defp retired_foundation_key(claim_id, request_key) do
    digest = :crypto.hash(:sha256, :erlang.term_to_binary({claim_id, request_key}))
    "groundside-demolished-foundation:" <> Base.encode16(digest, case: :lower)
  end

  def approved_placement_binding(%{item_id: item_id, key: key, revision: revision, root: root} = binding)
       when is_binary(item_id) and is_binary(key) and is_binary(revision) and is_binary(root) do
    # The binding must be explicitly configured on the server; no client or
    # source manifest can declare an inventory item's gameplay identity.
    configured = Application.get_env(:spacenova, :placeable_equipment, %{})

    case {Map.get(configured, item_id), Catalog.fetch(item_id)} do
      {^binding, {:ok, %{category: :equipment}}} -> {:ok, binding}
      _ -> {:error, :equipment_not_commissioned}
    end
  end

  def approved_placement_binding(_), do: {:error, :equipment_not_commissioned}

  @doc false
  def verify_placement_digests(binding, asset) do
    if binding[:model_sha256] == asset.manifest["glb_sha256"] and
         binding[:manifest_sha256] == asset.manifest_sha256,
      do: :ok,
      else: {:error, :equipment_revision_changed}
  end

  defp verify_machine!(%Core.Industry.Recipe{requirements: requirements},
         %Core.Industry.Anchor{} = anchor, facts) do
    unless requirements.manufacture.facility == anchor.kind and
             Core.Industry.Anchor.usable?(anchor, facts),
      do: Repo.rollback(:facility_unavailable)
  end

  defp verify_machine!(_, _, _), do: Repo.rollback(:facility_unavailable)

  defp recipe_revision(recipe) do
    :crypto.hash(:sha256, :erlang.term_to_binary(recipe, [:deterministic]))
    |> Base.encode16(case: :lower)
  end

  defp lock_account!(user_id) do
    case Repo.one(from a in PlayerAccount, where: a.id == ^user_id, lock: "FOR UPDATE") do
      nil -> Repo.rollback(:account_unavailable)
      account -> account
    end
  end

  defp lock_storage!(user_id, id) do
    query =
      from s in Storage,
        where: s.user_id == ^user_id and s.id == ^id,
        lock: "FOR UPDATE"

    case Repo.one(query) do
      nil -> Repo.rollback(:storage_unavailable)
      storage -> storage
    end
  end

  defp load(storage) do
    entries =
      Repo.all(from s in Stack, where: s.inventory_id == ^storage.id, order_by: s.id)
      |> Enum.map(fn s ->
        %Entry{
          id: s.id,
          item_id: s.item_id,
          quantity: s.quantity,
          slot: s.slot,
          condition: s.condition,
          charge_j: s.charge_j
        }
      end)

    %Container{
      mass_limit_g: storage.mass_limit_g,
      volume_limit_ml: storage.volume_limit_ml,
      entries: entries
    }
  end

  defp persist!(storage, before, updated) do
    old = Map.new(before.entries, &{&1.id, &1})
    new = Map.new(updated.entries, &{&1.id, &1})

    removed = Map.keys(old) -- Map.keys(new)

    if removed != [] do
      Repo.delete_all(from s in Stack, where: s.inventory_id == ^storage.id and s.id in ^removed)
    end

    Enum.each(new, fn {id, entry} ->
      attrs = %{quantity: entry.quantity, slot: entry.slot, condition: entry.condition, charge_j: entry.charge_j}

      case Map.get(old, id) do
        nil ->
          Repo.insert!(struct!(%Stack{id: id, inventory_id: storage.id, item_id: entry.item_id}, attrs))

        ^entry ->
          :ok

        _previous ->
          Repo.get!(Stack, id) |> Ecto.Changeset.change(attrs) |> Repo.update!()
      end
    end)
  end

  # Called only inside new successful grant/craft transactions. Replays,
  # retries, rejected settlements and equipment ownership confer no practice.
  # A custom catalog may deliberately omit a discipline; do not block crafting.
  defp record_practice!(user_id, discipline) do
    if Core.Skills.Catalog.discipline?(discipline) do
      unwrap!(SpaceNova.Skills.record_practice(user_id, discipline))
    end
    :ok
  end

  # Storage is created in the same transaction as the fixture that holds it, so
  # a container can never exist in the world without somewhere to put things.
  # Capacity comes from the blueprint; a rollback here takes the build with it.
  defp provision_container!(user_id, blueprint, %{"container" => anchor}) when is_binary(anchor) do
    {:ok, mass, volume} = Core.World.ConstructionBlueprints.capacity(blueprint)
    unwrap!(provision(user_id, "base", anchor, mass, volume))
  end

  defp provision_container!(_, _, _), do: :ok

  defp unwrap!({:ok, result}), do: result
  defp unwrap!({:error, reason}), do: Repo.rollback(reason)
end
