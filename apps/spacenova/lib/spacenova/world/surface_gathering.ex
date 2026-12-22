defmodule SpaceNova.World.SurfaceGathering do
  @moduledoc """
  Renewable playtest resources on the commissioned Earth surface. A harvested
  generation regenerates after a cooldown; durable receipts prevent duplicate
  grants. Depletion is per pilot, with no offline resource yield.
  Calls must originate in the serialized authenticated surface callback.
  """
  alias Core.Inventory.{Catalog, CutterPower}
  alias Core.World.CompiledSurface
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.World.ResourceHabitats

  @region "sol:surface:earth:arrival_site"
  @revision "eqg:a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"
  @reach 2.0
  @cut_reach 4.0
  @eye_height 1.7
  @target_height 0.70
  @target_radius 0.60
  @deposit_collision_radius 0.95
  @cut_gap_ms 1500
  @cooldown_seconds 60
  # Keep the entire developed settlement free of loose resource nodes.
  # AI3D Gateway's roads, buildings, paths and pad lie inside the graded
  # +/-70 m core. The extra 5 m is a conservative clearance margin.
  @settlement_half 75.0
  # Separate irregular debris patches along the eastern perimeter.
  # These are provisional authored locations, not a rectangular loot yard.
  # Preserve IDs, quantities and receipts as the world is refined.
  @nodes [
    # Freight-side discarded cargo and wiring.
    {"scrap-1", "scrap_metal", 3, 81.7, -23.4},
    {"polymer-1", "polymer_scrap", 2, 84.9, -28.1},
    {"wire-1", "copper_wire", 2, 79.6, -31.8},
    # Discarded electrical equipment beyond the power-station side.
    {"cell-1", "salvaged_energy_cell", 1, 89.3, 19.6},
    {"scrap-2", "scrap_metal", 3, 94.1, 23.2},
    {"wire-2", "copper_wire", 2, 91.8, 28.7},
    # A separate small debris field farther along the perimeter.
    {"polymer-2", "polymer_scrap", 2, 80.8, -64.5},
    {"cell-2", "salvaged_energy_cell", 1, 87.2, -61.3},
    {"scrap-3", "scrap_metal", 3, 83.5, -57.9}
  ]

  def outside_settlement?(x,z) when is_number(x) and is_number(z),
    do: max(abs(x),abs(z)) >= @settlement_half
  def outside_settlement?(_, _), do: false

  def enabled?, do: Application.get_env(:spacenova, :groundside_gathering_enabled, false)

  def gateway_available? do
    enabled?() and
      match?(
        %{id: @revision, resource_habitats: grid, gateway_posts: posts}
        when map_size(grid) > 0 and map_size(posts) == 3,
        CompiledSurface.current()
      )
  end

  defp authorized?(facts) do
    enabled?() and facts[:connected] == true and facts[:ground_supported] == true and
      facts[:region_id] == @region and facts[:surface_revision] == @revision and
      match?(%{id: @revision}, CompiledSurface.current())
  end

  # Wilderness sites are immutable environmental candidates. Retired
  # natural tutorial and ring IDs are never reused.
  defp cooldown(%{id: "hab-v1-loose_granite-" <> _}), do: 120
  defp cooldown(%{id: "hab-v1-" <> _, item_id: item}), do: ResourceHabitats.cooldown(item)
  defp cooldown(_), do: @cooldown_seconds

  def crafting_available?(facts), do: authorized?(facts)

  def source_key(node_id), do: "groundside-gather-v1:" <> node_id

  def in_reach?(%{x: x, z: z} = pilot, %{x: nx, z: nz} = node)
      when is_number(x) and is_number(z) and is_number(nx) and is_number(nz),
      do: (x - nx) * (x - nx) + (z - nz) * (z - nz) +
        (Map.get(pilot, :y, node[:y] || 0) - (node[:y] || 0)) ** 2 <= @reach * @reach
  def in_reach?(_, _), do: false

  defp nodes(%{x: px,z: pz} = pilot) do
    habitats = Map.get(CompiledSurface.current(),:resource_habitats,%{})
    candidates = (@nodes ++ ResourceHabitats.nearby(habitats,pilot))
      |> Enum.filter(fn {_,_,_,x,z} ->
        outside_settlement?(x,z) and (px-x)*(px-x)+(pz-z)*(pz-z) <= 96*96
      end)
      |> Enum.sort_by(fn {id,_,_,x,z} -> {(px-x)*(px-x)+(pz-z)*(pz-z),id} end)
    Enum.flat_map(candidates, fn {id, item_id, quantity, x, z} ->
      with {:ok, item} <- Catalog.fetch(item_id),
           profile = resource_profile(id, item_id, item.name),
           false <- CompiledSurface.suppressed?(x, z, Map.get(profile, :collision_radius, 0.25)),
           true <- CompiledSurface.valid?(x, z),
           {:ok, y} <- CompiledSurface.ground(x, z) do
        [%{id: id, item_id: item_id, name: item.name, quantity: quantity, x: x, y: y, z: z}
          |> Map.merge(profile)]
      else
        _ -> []
      end
    end)
  end

  defp nodes(_), do: []

  def snapshot(facts, now \\ DateTime.utc_now()) do
    if authorized?(facts) do
      receipts = Inventory.resource_receipts(facts.user_id)
      available = nodes(facts[:pilot])
      ready = Enum.flat_map(available, fn node ->
        last = Map.get(receipts, node.id)
        if Inventory.resource_ready?(last, now, cooldown(node)),
          do: [Map.merge(node, %{generation: Inventory.resource_generation(last), respawn_seconds: cooldown(node)})], else: []
      end)
      {:ok, personal} = Inventory.personal_snapshot(facts.user_id)
      projector_equipped = Enum.any?(personal.entries, &(&1.item_id == "construction_projector" and
        &1.slot in ["primary", "secondary"] and &1.condition > 0))
      blueprints = if projector_equipped,
        do: SpaceNova.World.SurfaceEquipment.construction_blueprints(facts.user_id), else: []
      claim = if projector_equipped do
        kit = Enum.find(personal.entries, &(&1.item_id == "territorial_claim" and
          is_nil(&1.slot) and &1.condition > 0 and &1.quantity > 0))
        owned = match?({:ok, _}, SpaceNova.World.TerritorialClaim.owned_bounds(facts.user_id, @region, @revision))
        %{owned: owned, entry_id: if(kit, do: kit.id, else: nil)}
      end
      {:ok, %{enabled: true, surface_revision: @revision, reach: @reach,
        cut_reach: @cut_reach, power: CutterPower.status(personal.entries), construction_blueprints: blueprints,
        territorial_claim: claim,
        recharge_available: recharge_location?(facts[:pilot]), nodes: Enum.take(ready,64)}}
    else
      {:ok, %{enabled: false, nodes: []}}
    end
  end

  def gather(facts, node_id, generation, now \\ DateTime.utc_now())

  def gather(facts, node_id, generation, now)
      when is_binary(node_id) and byte_size(node_id) in 1..64 and
           is_integer(generation) and generation >= 0 do
    with true <- authorized?(facts),
         %{x: x, z: z} = pilot <- facts[:pilot],
         %{x: nx, z: nz} = node <- Enum.find(nodes(pilot), &(&1.id == node_id)),
         :ok <- hand_method(node),
         true <- in_reach?(pilot, node),
         true <- reachable?(x, z, nx, nz),
         {:ok, inventory_id} <- personal_inventory(facts.user_id),
         {:ok, {status, _entry_id}} <-
           Inventory.gather_renewable(facts.user_id, inventory_id, node.id, node.item_id,
             node.quantity, generation, now, cooldown(node)) do
      {:ok, %{node_id: node.id, generation: generation, name: node.name, quantity: node.quantity,
        already_collected: status == :already_granted}}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :resource_unavailable_or_out_of_reach}
    end
  end
  def gather(_, _, _, _), do: {:error, :invalid_resource}

  # Derived from immutable server-side habitat identities, never client input.
  def resource_profile("hab-v1-loose_granite-" <> _, "granite", _name),
    do: %{method: "hand", shape: "loose_stone", label: "Loose granite"}
  def resource_profile(_id, item, name) when item in ["granite", "iron_ore"],
    do: %{method: "cut", shape: "deposit", label: name <> " deposit",
      target_height: @target_height, target_radius: @target_radius,
      collision_radius: @deposit_collision_radius}
  def resource_profile(_id, _item, name), do: %{method: "hand", shape: "loose", label: name}

  defp hand_method(%{method: "hand"}), do: :ok
  defp hand_method(_), do: {:error, :cutter_required}

  # The cutter is aimed through the actual horizontal AND vertical view.
  # A small tolerance accounts for a server pose one movement packet behind.
  # The existing terrain/body-path checks still reject blocked approaches.
  def cut_aimed?(%{x: x, z: z, yaw: yaw, pitch: pitch} = pilot, %{x: nx, y: ny, z: nz, method: "cut"})
      when is_number(x) and is_number(z) and is_number(yaw) and is_number(pitch) do
    with {:ok, ground} <- CompiledSurface.walking_ground(CompiledSurface.current(), x, z, Map.get(pilot, :y)) do
      dx = nx-x
      dy = ny+@target_height-ground-@eye_height
      dz = nz-z
      distance = :math.sqrt(dx*dx+dz*dz)
      projection = :math.sin(yaw)*:math.cos(pitch)*dx + :math.sin(pitch)*dy -
        :math.cos(yaw)*:math.cos(pitch)*dz
      radius = @target_radius+0.12
      length_squared = dx*dx+dy*dy+dz*dz
      distance >= 0.50 and distance <= @cut_reach and projection > 0 and
        length_squared > radius*radius and length_squared-projection*projection <= radius*radius
    else
      _ -> false
    end
  end
  def cut_aimed?(_, _), do: false

  @doc "One server-timed cutter heartbeat. Progress is private to the authenticated channel."
  def cut_tick(facts, node_id, generation, progress, now_ms, slot \\ "primary")

  def cut_tick(facts, node_id, generation, progress, now_ms, slot)
      when is_binary(node_id) and byte_size(node_id) in 1..64 and
           is_integer(generation) and generation >= 0 and is_integer(now_ms) and slot in ["primary", "secondary"] do
    with true <- authorized?(facts),
         %{x: x, z: z} = pilot <- facts[:pilot],
         %{x: nx, z: nz} = node <- Enum.find(nodes(pilot), &(&1.id == node_id)),
         true <- node.method == "cut",
         true <- cut_aimed?(pilot,node) and reachable?(x,z,nx,nz),
         {:ok, personal} <- Inventory.personal_snapshot(facts.user_id),
         {:ok, pack} <- CutterPower.ready(personal.entries, slot),
         %{id: cutter_id} <- CutterPower.cutter(personal.entries, slot) do
      key = {facts.user_id, node_id, generation, pack.id, slot, cutter_id}
      duration = CutterPower.duration_ms()
      next = case progress do
        %{key: ^key, last: last, started: started} when now_ms >= last and now_ms-last <= @cut_gap_ms ->
          %{key: key, started: started, last: now_ms}
        _ -> %{key: key, started: now_ms, last: now_ms}
      end
      elapsed = now_ms-next.started
      if elapsed >= duration do
        with {:ok, {status, _}} <- Inventory.mine_renewable(facts.user_id, node, generation,
               pack.id, DateTime.utc_now(), cooldown(node), slot, cutter_id) do
          power = case Inventory.personal_snapshot(facts.user_id) do
            {:ok, current} -> CutterPower.status(current.entries)
            _ -> nil
          end
          {:ok, {%{node_id: node_id, generation: generation, complete: true, progress: 1.0,
            name: node.name, quantity: node.quantity, already_collected: status == :already_granted,
            power: power}, nil}}
        end
      else
        last_receipt = Map.get(Inventory.resource_receipts(facts.user_id), node_id)
        if Inventory.resource_generation(last_receipt) == generation and
            Inventory.resource_ready?(last_receipt, DateTime.utc_now(), cooldown(node)) do
          {:ok, {%{node_id: node_id, generation: generation, complete: false,
            progress: elapsed / duration}, next}}
        else
          {:error, :resource_unavailable_or_out_of_reach}
        end
      end
    else
      {:error, _} = error -> error
      _ -> {:error, :resource_unavailable_or_out_of_reach}
    end
  end
  def cut_tick(_, _, _, _, _, _), do: {:error, :invalid_resource}

  # Free provisional settlement power service, limited to the developed core.
  defp recharge_location?(%{x: x,z: z}), do: max(abs(x),abs(z)) <= 70
  defp recharge_location?(_), do: false

  def recharge(facts) do
    if authorized?(facts) and recharge_location?(facts[:pilot]),
      do: Inventory.recharge_pack(facts.user_id), else: {:error, :charging_unavailable}
  end

  # Use the same short swept steps as movement on uneven ground.
  defp reachable?(x, z, nx, nz) do
    count = max(1, ceil(:math.sqrt((nx - x) * (nx - x) + (nz - z) * (nz - z)) / 0.18))
    Enum.all?(1..count, fn i ->
      a = (i - 1) / count
      b = i / count
      CompiledSurface.clear_step?(x + (nx - x) * a, z + (nz - z) * a,
        x + (nx - x) * b, z + (nz - z) * b)
    end)
  end

  def craft(facts, recipe_id, request_key) do
    if authorized?(facts) do
      with {:ok, {status, id}} <- Inventory.craft_personal(facts.user_id, recipe_id, request_key) do
        {:ok, %{entry_id: id, recipe_id: recipe_id, already_crafted: status == :already_crafted}}
      end
    else
      {:error, :crafting_unavailable}
    end
  end

  def compact(facts) do
    if authorized?(facts) do
      with {:ok, :compacted} <- Inventory.compact_personal(facts.user_id),
        do: {:ok, %{compacted: true}}
    else
      {:error, :crafting_unavailable}
    end
  end

  def change_slot(facts, entry_id, action, slot \\ nil)

  def change_slot(facts, entry_id, action, slot)
      when action in ["equip", "unequip"] and (is_nil(slot) or slot in ["primary", "secondary"]) do
    if authorized?(facts) do
      with {:ok, %{inventory_id: id}} when is_integer(id) <- Inventory.personal_snapshot(facts.user_id),
           {:ok, _} <- if(action == "equip", do: Inventory.equip(facts.user_id, id, entry_id, slot: slot),
             else: Inventory.unequip(facts.user_id, id, entry_id)) do
        {:ok, %{entry_id: entry_id}}
      else
        {:error, _} = error -> error
        _ -> {:error, :item_unavailable}
      end
    else
      {:error, :crafting_unavailable}
    end
  end

  def change_slot(_, _, _, _), do: {:error, :invalid_slot_request}

  defp personal_inventory(user_id) do
    case Inventory.personal_snapshot(user_id) do
      {:ok, %{inventory_id: nil}} ->
        with {:ok, storage} <- Inventory.provision(user_id, "personal", "personal", 100_000, 100_000),
          do: {:ok, storage.id}
      {:ok, %{inventory_id: id}} -> {:ok, id}
      error -> error
    end
  end
end
