defmodule SpaceNova.World.SurfaceEquipment do
  @moduledoc """
  Personal holdings, advisory equipment placement and starter territory surveys.
  Claim structures are settled on grid sockets. General equipment remains survey-only.
  """
  import Ecto.Query
  alias Core.Inventory.{Catalog, CutterPower}
  alias Core.World.{ClaimFoundation, CompiledSurface, EquipmentPlacement, EquipmentCollision, Territory}
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.Repo
  alias SpaceNova.World.{EquipmentAsset, PlacedEquipment, TerritorialClaim, EquipmentRestoration, SurfaceGathering}

  def inventory(user_id) do
    with {:ok, personal} <- Inventory.personal_snapshot(user_id) do
      entries = Enum.map(personal.entries, fn entry ->
        definition = case Catalog.fetch(entry.item_id) do
          {:ok, definition} -> definition
          :error -> nil
        end
        name = if(definition, do: definition.name, else: entry.item_id)
        %{
          id: entry.id, item_id: entry.item_id,
          category: if(definition, do: Atom.to_string(definition.category), else: nil),
          mass_g: if(definition, do: definition.mass_g, else: nil),
          volume_ml: if(definition, do: definition.volume_ml, else: nil),
          wearable_slot: if(definition && definition.requirements.slot,
            do: Atom.to_string(definition.requirements.slot), else: nil),
          held_slots: if(definition, do: definition.held_slots, else: []),
          quantity: entry.quantity, condition: entry.condition, slot: entry.slot,
          previewable: is_nil(entry.slot) and entry.condition > 0 and
            (entry.item_id == "territorial_claim" or match?({:ok, _}, configured_binding(entry.item_id)))
        }
        |> Map.merge(inventory_name_and_charge(entry, name))
      end)
      {:ok, %{inventory_id: personal.inventory_id, entries: entries}}
    end
  end

  # Names are a read-model presentation of persisted instance charge, never
  # a new catalog ID or an item conversion. Nil is the existing full-charge state.
  defp inventory_name_and_charge(%{item_id: "basic_power_pack"} = entry, name) do
    if CutterPower.valid_charge?(entry) do
      remaining = CutterPower.charge(entry)
      %{name: if(remaining == 0, do: "Depleted " <> name, else: name),
        charge_j: remaining, capacity_j: CutterPower.capacity()}
    else
      %{name: name}
    end
  end

  defp inventory_name_and_charge(_entry, name), do: %{name: name}

  @doc "Describe a locally installable, owned equipment revision; never send model bytes."
  def preview_asset(user_id, entry_id, facts) do
    with {:ok, personal} <- Inventory.personal_snapshot(user_id),
         %{item_id: "territorial_claim", slot: nil, condition: condition} when condition > 0 <-
           Enum.find(personal.entries, &(&1.id == entry_id)) do
      if facts[:user_id] == user_id and SurfaceGathering.crafting_available?(facts) do
        manifest = Territory.manifest()
        {:ok, %{entry_id: entry_id, kind: "territorial_claim", surface_revision: facts.surface_revision,
          collision: manifest["collision"], interaction: manifest["interaction"],
          half: Territory.half(), can_confirm: true}}
      else
        {:error, :placement_not_authorized}
      end
    else
      _ -> preview_bound_asset(user_id, entry_id, facts)
    end
  end

  defp preview_bound_asset(user_id, entry_id, facts) do
    with true <- facts[:user_id] == user_id and facts[:connected] == true and
                   facts[:ground_supported] == true,
         {:ok, personal} <- Inventory.personal_snapshot(user_id),
         %{slot: nil, condition: condition} = entry when condition > 0 <-
           Enum.find(personal.entries, &(&1.id == entry_id)),
         {:ok, binding} <- configured_binding(entry.item_id),
         {:ok, asset} <- EquipmentAsset.load(binding.root, binding.key, binding.revision),
         :ok <- Inventory.verify_placement_digests(binding, asset) do
      {:ok, %{
        entry_id: entry.id, asset_key: asset.key, asset_revision: asset.revision,
        model_sha256: asset.manifest["glb_sha256"],
        model_bytes: asset.manifest["glb_bytes"],
        manifest_sha256: asset.manifest_sha256,
        surface_revision: facts.surface_revision,
        collision: asset.manifest["collision"], interaction: asset.manifest["interaction"],
        can_confirm: false
      }}
    else
      {:error, _} = error -> error
      _ -> {:error, :equipment_unavailable}
    end
  end

  def preview(user_id, entry_id, proposal, facts) do
    with {:ok, %{kind: "territorial_claim"} = descriptor} <- preview_asset(user_id, entry_id, facts),
         {:ok, equipment} <- EquipmentRestoration.candidate(facts.region_id, facts.surface_revision),
         {:ok, pose} <- TerritorialClaim.candidate(facts, proposal, TerritorialClaim.rows(facts.region_id), equipment) do
      {:ok, Map.merge(descriptor, %{pose: pose, territory: Territory.bounds(pose.x, pose.z)})}
    else
      {:ok, _} -> preview_bound(user_id, entry_id, proposal, facts)
      {:error, reason} -> {:error, reason}
    end
  end

  defp preview_bound(user_id, entry_id, proposal, facts) do
    with true <- facts[:user_id] == user_id and facts[:connected] == true and
                   facts[:ground_supported] == true,
         {:ok, personal} <- Inventory.personal_snapshot(user_id),
         %{slot: nil, condition: condition} = entry when condition > 0 <-
           Enum.find(personal.entries, &(&1.id == entry_id)),
         {:ok, binding} <- configured_binding(entry.item_id),
         {:ok, asset} <- EquipmentAsset.load(binding.root, binding.key, binding.revision),
         :ok <- Inventory.verify_placement_digests(binding, asset),
         {:ok, terrain} <- CompiledSurface.equipment_candidate(facts.surface_revision),
         {:ok, existing} <- region_bounds(facts.region_id, facts.surface_revision),
         {:ok, pose} <- EquipmentPlacement.validate(
           asset.manifest, proposal, facts.pilot, existing ++ facts.occupied_bounds ++ EquipmentCollision.protected_bounds(), terrain
         ) do
      {:ok, %{
        entry_id: entry.id, item_id: entry.item_id,
        asset_key: asset.key, asset_revision: asset.revision,
        model_sha256: asset.manifest["glb_sha256"],
        manifest_sha256: asset.manifest_sha256,
        collision: asset.manifest["collision"], pose: pose,
        can_confirm: false, status: "survey_only"
      }}
    else
      {:error, _} = error -> error
      _ -> {:error, :equipment_unavailable}
    end
  end

  @doc "Read researched construction designs."
  def construction_blueprints(user_id) do
    alias Core.World.ConstructionBlueprints
    if SpaceNova.Research.researched?(user_id, ConstructionBlueprints.technology()),
      do: ConstructionBlueprints.all(), else: []
  end

  @doc "Project a researched blueprint using an actual equipped construction projector."
  def construction_project(user_id, blueprint_id, slot, facts, proposal \\ nil) do
    alias Core.World.ConstructionBlueprints
    with true <- facts[:user_id] == user_id and SpaceNova.World.SurfaceGathering.crafting_available?(facts),
         {:ok, personal} <- Inventory.personal_snapshot(user_id),
         true <- slot in ["primary", "secondary"] and Enum.any?(personal.entries, fn entry ->
           entry.item_id == "construction_projector" and entry.slot == slot and entry.condition > 0
         end),
         %{} = pack <- CutterPower.equipped_pack(personal.entries),
         true <- CutterPower.charge(pack) > 0,
         true <- SpaceNova.Research.researched?(user_id, ConstructionBlueprints.technology()),
         {:ok, blueprint} <- ConstructionBlueprints.fetch(blueprint_id) do
      held = personal.entries |> Enum.filter(&(&1.item_id == "granite" and is_nil(&1.slot) and &1.condition > 0))
        |> Enum.map(& &1.quantity) |> Enum.sum()
      manifest = ConstructionBlueprints.manifest(blueprint)
      claim = case TerritorialClaim.owned(user_id, facts.region_id, facts.surface_revision) do
        {:ok, row} -> row
        _ -> nil
      end
      anchor = if claim,
        do: %{id: claim.id, x: claim.x, z: claim.z, yaw: 0.0}, else: nil
      descriptor = %{blueprint: blueprint, surface_revision: facts.surface_revision, claim_anchor: anchor,
        collision: manifest["collision"], interaction: manifest["interaction"],
        granite_held: held, can_confirm: false, status: "survey_only", half: Territory.half()}
      cond do
        is_nil(proposal) -> {:ok, descriptor}
        is_nil(claim) -> {:error, :territorial_claim_required}
        not on_level?(claim, Map.get(proposal, :level, 0), facts) -> {:error, :wrong_storey}
        blueprint.socket == "foundation" and Map.get(proposal, :level, 0) != 0 -> {:error, :wrong_storey}
        blueprint.id == "granite_foundation" ->
          with {:ok, cell} <- ClaimFoundation.cell(proposal, claim),
               :ok <- ClaimFoundation.buildable(claim, cell),
               {:ok, pose} <- foundation_pose(claim, blueprint, cell, facts, Map.get(proposal, :lift, 0)) do
            cost = blueprint.granite * round(pose.foundation.thickness_m / ClaimFoundation.thickness())
            {:ok, Map.merge(descriptor, %{pose: pose, granite_cost: cost, can_confirm: held >= cost,
              status: "claim_foundation", claim_id: claim.id})}
          end
        is_number(claim.foundation_top_y) ->
          with {:ok, terrain} <- CompiledSurface.equipment_candidate(facts.surface_revision, :clearing),
               {:ok, piece, record} <- Core.World.ClaimPiece.project(claim, blueprint, stage_container(blueprint, proposal), terrain),
               :ok <- demolition_reach(piece.bounds, facts, piece.socket, piece.y, piece.y + piece.height),
               true <- terrain.clear.(piece.bounds, {piece.y, piece.y + piece.height}) do
            cost = Core.World.ClaimPiece.cost(blueprint, piece.level)
            {:ok, Map.merge(descriptor, %{pose: piece, record: record, granite_cost: cost,
              can_confirm: held >= cost, status: "claim_piece", claim_id: claim.id})}
          else
            {:error, :demolition_occupied} -> {:error, :placement_blocked}
            {:error, :demolition_out_of_reach} -> {:error, :placement_out_of_reach}
            {:error, _} = error -> error
            _ -> {:error, :placement_blocked}
          end
        true ->
          with {:ok, terrain} <- CompiledSurface.equipment_candidate(facts.surface_revision, :territory),
               {:ok, existing} <- EquipmentRestoration.candidate(facts.region_id, facts.surface_revision),
               {:ok, pose} <- EquipmentPlacement.validate(manifest, proposal, facts.pilot,
                 placement_bounds(existing) ++ facts.occupied_bounds ++ Territory.protected_bounds(), terrain),
               true <- Territory.contains?(Territory.bounds(claim), pose.bounds) do
            {:ok, Map.put(descriptor, :pose, pose)}
          else
            {:error, _} = error -> error
            _ -> {:error, :outside_owned_territory}
          end
      end
    else
      {:error, _} = error -> error
      _ -> {:error, :projector_power_or_research_required}
    end
  end

  @doc "Authorize a demolition target and bind confirmation to its current persisted state."
  def demolition_preview(user_id, claim_id, slot, kind, cell, facts) do
    with true <- facts[:user_id] == user_id and SurfaceGathering.crafting_available?(facts),
         {:ok, personal} <- Inventory.personal_snapshot(user_id),
         true <- slot in ["primary", "secondary"] and Enum.any?(personal.entries, fn entry ->
           entry.item_id == "construction_projector" and entry.slot == slot and entry.condition > 0
         end),
         %{} = pack <- CutterPower.equipped_pack(personal.entries),
         true <- CutterPower.charge(pack) > 0,
         {:ok, claim} <- TerritorialClaim.owned(user_id, facts.region_id, facts.surface_revision),
         true <- claim.id == claim_id,
         {:ok, row} <- TerritorialClaim.descriptor(claim, facts.surface_revision),
         level = Map.get(facts, :level, 0),
         true <- on_level?(claim, level, facts),
         true <- level == 0 or kind not in ["claim", "foundation"],
         {:ok, target} <- demolition_target(claim, row, kind, cell, level),
         :ok <- demolition_reach(target.bounds, facts, kind, target[:bottom], target[:top]) do
      # The token becomes stale after any mutation of this claim, even when
      # a later foundation occupies the same coordinates.
      token = :crypto.hash(:sha256, :erlang.term_to_binary(
        {claim.id, claim.updated_at, claim.foundation_request_key, claim.foundation_tiles, claim.pieces, kind, cell, level}, [:deterministic]))
        |> Base.encode16(case: :lower)
      {:ok, Map.merge(target, %{claim_id: claim.id, kind: kind, token: token})}
    else
      {:error, _} = error -> error
      _ -> {:error, :demolition_not_authorized}
    end
  end

  defp demolition_target(claim, row, "claim", {0, 0}, 0) do
    if ClaimFoundation.built_cells(claim) == [] do
      {:ok, %{bounds: row.bounds, item_id: "territorial_claim", quantity: 1}}
    else
      {:error, :remove_foundations_first}
    end
  end

  defp demolition_target(claim, _row, "foundation", cell, 0) do
    remaining = if cell == {0, 0}, do: %{claim | foundation_top_y: nil, foundation_request_key: nil},
      else: %{claim | foundation_tiles: Map.delete(claim.foundation_tiles, ClaimFoundation.key(cell))}
    with :ok <- ClaimFoundation.removable(claim, cell),
         {:ok, _} <- Core.World.ClaimPiece.restore(remaining),
         {:ok, blueprint} <- Core.World.ConstructionBlueprints.fetch("granite_foundation") do
      pose = ClaimFoundation.proposal(claim, cell)
      recovered = Core.World.ClaimPiece.refund(blueprint.granite * ClaimFoundation.blocks(claim, cell))
      {:ok, %{bounds: ClaimFoundation.bounds(pose.x, pose.z), item_id: "granite", quantity: recovered}}
    end
  end

  defp demolition_target(claim, row, socket, {i, j} = cell, level) do
    key = Core.World.ClaimPiece.key(cell, socket, level)
    with true <- socket in Core.World.ClaimPiece.sockets(),
         %{} = piece <- Enum.find(row.pieces, &(&1.level == level and &1.socket == socket and &1.i == i and &1.j == j)),
         :ok <- emptied(piece),
         {:ok, _} <- Core.World.ClaimPiece.restore(%{claim | pieces: Map.delete(claim.pieces, key)}) do
      {:ok, %{bounds: piece.bounds, item_id: "granite", bottom: piece.y, top: piece.y + piece.height, quantity: Core.World.ClaimPiece.refund(Core.World.ClaimPiece.cost(piece.blueprint, level))}}
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_demolition_target}
    end
  end

  # The map process supplies feet height from the accepted path. The request
  # identifies a storey but cannot move the builder to it.
  @levels 0..(Core.World.Territory.storeys() - 1)
  defp on_level?(%{foundation_top_y: top}, level, %{pilot: pilot}) when level in @levels do
    y = Map.get(pilot, :y)
    cond do
      not is_number(top) or not is_number(y) -> level == 0
      level == 0 -> y < top + Core.World.ClaimPiece.pitch()/2
      true -> round((y - top) / Core.World.ClaimPiece.pitch()) == level
    end
  end
  defp on_level?(_, _, _), do: false

  # Nothing that holds cargo may be torn down while it still holds it. Refusing
  # is the only rule that neither strands stacks at an unreachable anchor nor
  # overflows the pilot's pack trying to hand them back.
  defp emptied(%{container: id}) when is_binary(id) do
    if SpaceNova.World.ClaimContainer.empty?(id), do: :ok, else: {:error, :container_not_empty}
  end

  defp emptied(_), do: :ok

  # Container identity is minted here, never accepted from the client: the
  # proposal that reaches this module is rebuilt from whitelisted keys upstream.
  # A survey mints an identity it throws away; only a confirmed build persists one.
  defp stage_container(%{socket: "fixture"}, proposal) when is_map(proposal),
    do: Map.put(proposal, :container, Ecto.UUID.generate())
  defp stage_container(_, proposal), do: proposal

  defp demolition_reach(bounds, facts, kind, bottom, top) do
    cond do
      not in_reach?(bounds, facts.pilot, 4.0) -> {:error, :demolition_out_of_reach}
      occupied?(bounds, facts, bottom, top, kind) -> {:error, :demolition_occupied}
      true -> :ok
    end
  end

  defp in_reach?(bounds, pilot, distance) do
    cx = (bounds.min_x + bounds.max_x) / 2
    cz = (bounds.min_z + bounds.max_z) / 2
    (pilot.x - cx) ** 2 + (pilot.z - cz) ** 2 <= distance * distance
  end

  defp occupied?(bounds, %{pilot: %{x: x, z: z}} = facts, bottom, top, kind) do
    own = %{y: Map.get(facts.pilot, :y), min_x: x - 0.30, max_x: x + 0.30, min_z: z - 0.30, max_z: z + 0.30}

    Enum.any?([own | Map.get(facts, :occupied_bounds, [])], fn b ->
      y = Map.get(b, :y)
      intersects = if is_number(y) and is_number(bottom) and is_number(top),
        do: y + 1.8 > bottom and y <= top + 0.001, else: kind != "roof"
      intersects and b.min_x <= bounds.max_x and b.max_x >= bounds.min_x and
        b.min_z <= bounds.max_z and b.max_z >= bounds.min_z
    end)
  end

  def door_pieces(claim, {i, j} = cell, socket, open, facts) when is_boolean(open) do
    level = Map.get(facts, :level, 0)
    with true <- on_level?(claim, level, facts),
         {:ok, pieces} <- Core.World.ClaimPiece.restore(claim),
         %{blueprint: %{shape: "doorway"}} = door <-
           Enum.find(pieces, &(&1.level == level and &1.i == i and &1.j == j and &1.socket == socket)) do
      cond do
        not in_reach?(door.bounds, facts.pilot, 2.5) -> {:error, :door_out_of_reach}
        not open and occupied?(door.bounds, facts, door.y, door.y + door.height, socket) -> {:error, :doorway_occupied}
        true ->
          key = Core.World.ClaimPiece.key(cell, socket, level)
          {:ok, Map.update!(claim.pieces, key, &Map.put(&1, "open", open))}
      end
    else
      _ -> {:error, :invalid_door}
    end
  end

  @doc """
  Locate a reachable storage fixture on the caller's storey.

  Reach and storey are checked here for the same reason doors check them: a
  client may name any cell, but a pilot can only touch what is next to them.
  """
  def container_piece(claim, {i, j}, facts) do
    level = Map.get(facts, :level, 0)

    with true <- on_level?(claim, level, facts),
         {:ok, pieces} <- Core.World.ClaimPiece.restore(claim),
         %{container: id} = piece when is_binary(id) <-
           Enum.find(pieces, &(&1.level == level and &1.i == i and &1.j == j and &1.socket == "fixture")) do
      if in_reach?(piece.bounds, facts.pilot, 2.5),
        do: {:ok, piece},
        else: {:error, :container_out_of_reach}
    else
      _ -> {:error, :invalid_container}
    end
  end

  # Canonical grid cells are disjoint except for shared edges. Only the
  # centre cell ignores its own pedestal; extensions retain that collision.
  defp foundation_pose(claim, blueprint, cell, facts, lift) do
    proposal = ClaimFoundation.proposal(claim, cell)
    with {:ok, terrain} <- CompiledSurface.equipment_candidate(facts.surface_revision, :clearing),
         {:ok, existing} <- EquipmentRestoration.candidate(facts.region_id, facts.surface_revision),
         occupied = Enum.flat_map(existing, fn row ->
           if row.id == claim.id do
             if cell == {0, 0}, do: [], else: [row.bounds]
           else
             placement_bounds([row])
           end
         end),
         {:ok, pose} <- EquipmentPlacement.validate(Core.World.ConstructionBlueprints.manifest(blueprint),
           proposal, facts.pilot, occupied ++ facts.occupied_bounds ++ Territory.protected_bounds(), Map.put(terrain, :relief, 2.0)),
         true <- Territory.contains?(Territory.bounds(claim), pose.bounds),
         {:ok, foundation} <- ClaimFoundation.column(claim, cell, pose.y, pose.terrain_low, lift),
         top = foundation.top_y,
         true <- (cell != {0, 0} or ClaimFoundation.valid?(foundation, claim.x, claim.y, claim.z)),
         true <- terrain.clear.(pose.bounds, {top, top + 1.8}) do
      {:ok, Map.merge(pose, %{y: top - foundation.thickness_m, foundation: foundation})}
    else
      {:error, _} = error -> error
      _ -> {:error, :placement_blocked}
    end
  end

  defp placement_bounds(rows) do
    Enum.flat_map(rows, fn row ->
      [row.bounds | Enum.map(ClaimFoundation.surfaces(row), & &1.bounds)]
    end)
  end

  defp configured_binding(item_id) do
    Application.get_env(:spacenova, :placeable_equipment, %{})
    |> Map.get(item_id)
    |> Inventory.approved_placement_binding()
  end

  defp region_bounds(region, revision) do
    limit = EquipmentCollision.limit()
    rows = Repo.all(from p in PlacedEquipment, where: p.region_id == ^region, limit: ^limit)
    cond do
      length(rows) >= limit -> {:error, :equipment_collision_capacity}
      Enum.any?(rows, &(&1.surface_revision != revision)) -> {:error, :placement_revision_mismatch}
      true ->
      {:ok, Enum.map(rows, fn p ->
        %{min_x: p.bounds["min_x"], max_x: p.bounds["max_x"],
          min_z: p.bounds["min_z"], max_z: p.bounds["max_z"]}
      end)}
    end
  end
end
