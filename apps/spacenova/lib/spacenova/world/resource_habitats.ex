defmodule SpaceNova.World.ResourceHabitats do
  @moduledoc "Immutable, revision-bound habitat candidates, spatially grouped for nearby queries."
  @cell 48
  @reach 96.0
  # A full granite deposit supplies two standard foundation blocks.
  # mineral_sites/1 assigns loose stones and iron ore their own smaller yields.
  @types %{"plant_fibre" => {4, 60}, "branch" => {2, 120}, "granite" => {12, 300}, "iron_ore" => {2, 300}}

  def decode(%{"schema" => "spacenova.resource_habitats.v1", "archive_sha256" => sha,
               "cell_m" => @cell, "nodes" => nodes}, sha)
      when is_list(nodes) and length(nodes) <= 240_000 do
    Enum.reduce_while(nodes, {:ok, %{}, MapSet.new()}, fn row, {:ok, grid, ids} ->
      with {:ok, {id, _, _, x, z} = node} <- validate(row),
           false <- MapSet.member?(ids, id) do
        {:cont, {:ok, Map.update(grid, cell(x,z), [node], &[node | &1]), MapSet.put(ids,id)}}
      else
        _ -> {:halt, {:error, :invalid_resource_habitats}}
      end
    end)
    |> case do
      {:ok, grid, _} -> {:ok, mineral_sites(grid)}
      error -> error
    end
  end
  def decode(_, _), do: {:error, :invalid_resource_habitats}

  defp validate(%{"id" => id, "item" => item, "x" => x, "z" => z})
       when is_binary(id) and is_number(x) and is_number(z) and abs(x) < 8000 and abs(z) < 8000 do
    {cx,cz} = cell(x,z)
    with true <- item in ["plant_fibre", "branch", "granite"],
         {quantity, _} <- Map.get(@types,item),
         true <- id == "hab-v1-#{item}-#{cx}_#{cz}",
         true <- max(abs(x),abs(z)) >= 25 do
      {:ok, {id,item,quantity,x,z}}
    else
      _ -> {:error, :invalid_resource_site}
    end
  end
  defp validate(_), do: {:error, :invalid_resource_site}

  # Existing rock candidates near a branch/tree habitat may be mineralized.
  # Retain coordinates and keep most granite sites; no sidecar rewrite or
  # overlapping second deposit. Separate loose-stone and ore IDs retain the
  # old deposit receipts without changing a historical grant quantity.
  defp mineral_sites(grid) do
    Map.new(grid, fn {{cx,cz} = key, nodes} ->
      converted = Enum.map(nodes, fn
        {_, "granite", _, x, z} = node ->
          wooded = Integer.mod(cx*17+cz*31,4) == 0 and Enum.any?(for(dx <- -2..2, dz <- -2..2, do: {cx+dx,cz+dz}), fn k ->
            Enum.any?(Map.get(grid,k,[]), fn
              {_, "branch", _, bx, bz} -> (x-bx)*(x-bx)+(z-bz)*(z-bz) <= 72*72
              _ -> false
            end)
          end)
          cond do
            wooded -> {"hab-v1-iron_ore-#{cx}_#{cz}", "iron_ore", 2, x, z}
            Integer.mod(cx*17+cz*31,4) == 1 ->
              {"hab-v1-loose_granite-#{cx}_#{cz}", "granite", 1, x, z}
            true -> node
          end
        node -> node
      end)
      {key, converted}
    end)
  end

  defp cell(x,z), do: {floor(x / @cell),floor(z / @cell)}
  def cooldown(item) do
    case Map.get(@types,item) do
      {_, seconds} -> seconds
      nil -> 60
    end
  end

  def nearby(grid, %{x: x,z: z}) when is_map(grid) and is_number(x) and is_number(z) do
    {x0,z0}=cell(x-@reach,z-@reach)
    {x1,z1}=cell(x+@reach,z+@reach)
    for cz <- z0..z1, cx <- x0..x1,
        {_,_,_,nx,nz}=node <- Map.get(grid,{cx,cz},[]),
        (x-nx)*(x-nx)+(z-nz)*(z-nz) <= @reach*@reach, do: node
  end
  def nearby(_, _), do: []
end
