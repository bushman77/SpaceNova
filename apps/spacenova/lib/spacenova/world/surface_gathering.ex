defmodule SpaceNova.World.SurfaceGathering do
  @moduledoc """
  Local playtest resource nodes on the commissioned Earth surface. Each
  finite node can be collected once per pilot, using durable grant receipts.
  No shared-world depletion, regeneration, offline yield or story settlement.
  Calls must originate in the serialized authenticated surface callback.
  """
  import Ecto.Query
  alias Core.Inventory.Catalog
  alias Core.World.CompiledSurface
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.IndustrialInventory.Grant
  alias SpaceNova.Repo

  @region "sol:surface:earth:arrival_site"
  @revision "eqg:a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"
  @reach 2.0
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

  def crafting_available?(facts), do: authorized?(facts)

  def source_key(node_id), do: "groundside-gather-v1:" <> node_id

  def in_reach?(%{x: x, z: z}, %{x: nx, z: nz})
      when is_number(x) and is_number(z) and is_number(nx) and is_number(nz),
      do: (x - nx) * (x - nx) + (z - nz) * (z - nz) <= @reach * @reach
  def in_reach?(_, _), do: false

  defp nodes do
    Enum.flat_map(@nodes, fn {id, item_id, quantity, x, z} ->
      with {:ok, item} <- Catalog.fetch(item_id),
           true <- CompiledSurface.valid?(x, z),
           true <- CompiledSurface.clear_step?(0.0, 8.0, x, z),
           {:ok, y} <- CompiledSurface.ground(x, z) do
        [%{id: id, item_id: item_id, name: item.name, quantity: quantity, x: x, y: y, z: z}]
      else
        _ -> []
      end
    end)
  end

  def snapshot(facts) do
    if authorized?(facts) do
      available = nodes()
      keys = Enum.map(available, &source_key(&1.id))
      user_id = facts.user_id
      consumed = Repo.all(from g in Grant,
        where: g.user_id == ^user_id and g.source_key in ^keys, select: g.source_key)
      used = MapSet.new(consumed)
      {:ok, %{enabled: true, surface_revision: @revision, reach: @reach,
        nodes: Enum.reject(available, &MapSet.member?(used, source_key(&1.id)))}}
    else
      {:ok, %{enabled: false, nodes: []}}
    end
  end

  def gather(facts, node_id) when is_binary(node_id) and byte_size(node_id) in 1..64 do
    with true <- authorized?(facts),
         %{x: nx, z: nz} = node <- Enum.find(nodes(), &(&1.id == node_id)),
         %{x: x, z: z} = pilot <- facts[:pilot],
         true <- in_reach?(pilot, node),
         true <- CompiledSurface.clear_step?(x, z, nx, nz),
         {:ok, inventory_id} <- personal_inventory(facts.user_id),
         {:ok, {status, _entry_id}} <-
           Inventory.grant(facts.user_id, inventory_id, node.item_id, node.quantity, source_key(node.id)) do
      {:ok, %{node_id: node.id, name: node.name, quantity: node.quantity,
        already_collected: status == :already_granted}}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :resource_unavailable_or_out_of_reach}
    end
  end
  def gather(_, _), do: {:error, :invalid_resource}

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
