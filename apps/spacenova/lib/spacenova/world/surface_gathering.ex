defmodule SpaceNova.World.SurfaceGathering do
  @moduledoc """
  Renewable playtest resources on the commissioned Earth surface. A harvested
  generation regenerates after a cooldown; durable receipts prevent duplicate
  grants. Depletion is per pilot, with no offline resource yield.
  Calls must originate in the serialized authenticated surface callback.
  """
  alias Core.Inventory.Catalog
  alias Core.World.CompiledSurface
  alias SpaceNova.IndustrialInventory, as: Inventory

  @region "sol:surface:earth:arrival_site"
  @revision "eqg:a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"
  @reach 2.0
  @cooldown_seconds 60
  # Fixed positions and stable IDs: never reassign a consumed node to a
  # different material. Runtime geometry checks omit obstructed nodes.
  @nodes [
    {"fibre-1", "plant_fibre", 4, -2.5, 10.0},
    {"scrap-1", "scrap_metal", 3, 2.5, 10.0},
    {"granite-1", "granite", 2, -4.5, 8.0},
    {"polymer-1", "polymer_scrap", 2, 4.5, 8.0},
    {"branch-1", "branch", 2, -2.5, 6.0},
    {"wire-1", "copper_wire", 2, 2.5, 6.0},
    {"cell-1", "salvaged_energy_cell", 1, -4.5, 12.0},
    {"scrap-2", "scrap_metal", 3, 4.5, 12.0},
    {"fibre-2", "plant_fibre", 4, -2.5, 14.0},
    {"polymer-2", "polymer_scrap", 2, 2.5, 14.0},
    {"wire-2", "copper_wire", 2, -4.5, 4.0},
    {"cell-2", "salvaged_energy_cell", 1, 4.5, 4.0},
    {"scrap-3", "scrap_metal", 3, 6.5, 10.0},
    {"fibre-3", "plant_fibre", 4, -6.5, 10.0}
  ]

  def enabled?, do: Application.get_env(:spacenova, :groundside_gathering_enabled, false)

  defp authorized?(facts) do
    enabled?() and facts[:connected] == true and facts[:ground_supported] == true and
      facts[:region_id] == @region and facts[:surface_revision] == @revision and
      match?(%{id: @revision}, CompiledSurface.current())
  end

  # Resource sites beyond the terminal. Candidate positions are filtered by
  # actual collision support and local clearance; no fabricated terrain.
  @outer_nodes (for {radius, ring} <- [{35.0, 1}, {75.0, 2}, {125.0, 3}, {200.0, 4}],
      {item, qty, i} <- [{"plant_fibre", 4, 0}, {"scrap_metal", 3, 1}, {"granite", 2, 2},
        {"polymer_scrap", 2, 3}, {"branch", 2, 4}, {"copper_wire", 2, 5}, {"salvaged_energy_cell", 1, 6}] do
    angle = (i * 2 * :math.pi() / 7) + ring * 0.28
    {"field-#{ring}-#{i}", item, qty, Float.round(:math.cos(angle) * radius, 2),
      Float.round(:math.sin(angle) * radius, 2)}
  end)

  def crafting_available?(facts), do: authorized?(facts)

  def source_key(node_id), do: "groundside-gather-v1:" <> node_id

  def in_reach?(%{x: x, z: z}, %{x: nx, z: nz})
      when is_number(x) and is_number(z) and is_number(nx) and is_number(nz),
      do: (x - nx) * (x - nx) + (z - nz) * (z - nz) <= @reach * @reach
  def in_reach?(_, _), do: false

  defp nodes do
    Enum.flat_map(@nodes ++ @outer_nodes, fn {id, item_id, quantity, x, z} ->
      with {:ok, item} <- Catalog.fetch(item_id),
           true <- CompiledSurface.valid?(x, z),
           {:ok, y} <- CompiledSurface.ground(x, z) do
        [%{id: id, item_id: item_id, name: item.name, quantity: quantity, x: x, y: y, z: z}]
      else
        _ -> []
      end
    end)
  end

  def snapshot(facts, now \\ DateTime.utc_now()) do
    if authorized?(facts) do
      receipts = Inventory.resource_receipts(facts.user_id)
      available = nodes()
      ready = Enum.flat_map(available, fn node ->
        last = Map.get(receipts, node.id)
        if Inventory.resource_ready?(last, now, @cooldown_seconds),
          do: [Map.put(node, :generation, Inventory.resource_generation(last))], else: []
      end)
      {:ok, %{enabled: true, surface_revision: @revision, reach: @reach,
        respawn_seconds: @cooldown_seconds, nodes: ready}}
    else
      {:ok, %{enabled: false, nodes: []}}
    end
  end

  def gather(facts, node_id, generation, now \\ DateTime.utc_now())

  def gather(facts, node_id, generation, now)
      when is_binary(node_id) and byte_size(node_id) in 1..64 and
           is_integer(generation) and generation >= 0 do
    with true <- authorized?(facts),
         %{x: nx, z: nz} = node <- Enum.find(nodes(), &(&1.id == node_id)),
         %{x: x, z: z} = pilot <- facts[:pilot],
         true <- in_reach?(pilot, node),
         true <- reachable?(x, z, nx, nz),
         {:ok, inventory_id} <- personal_inventory(facts.user_id),
         {:ok, {status, _entry_id}} <-
           Inventory.gather_renewable(facts.user_id, inventory_id, node.id, node.item_id,
             node.quantity, generation, now, @cooldown_seconds) do
      {:ok, %{node_id: node.id, generation: generation, name: node.name, quantity: node.quantity,
        already_collected: status == :already_granted}}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :resource_unavailable_or_out_of_reach}
    end
  end
  def gather(_, _, _, _), do: {:error, :invalid_resource}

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

  def change_slot(facts, entry_id, action) when action in ["equip", "unequip"] do
    if authorized?(facts) do
      with {:ok, %{inventory_id: id}} when is_integer(id) <- Inventory.personal_snapshot(facts.user_id),
           {:ok, _} <- if(action == "equip", do: Inventory.equip(facts.user_id, id, entry_id),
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
