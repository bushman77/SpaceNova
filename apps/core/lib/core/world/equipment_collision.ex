defmodule Core.World.EquipmentCollision do
  @moduledoc """
  Swept horizontal body checks with height intervals for stacked claim pieces.
  The database adapter owns durable instances; Core owns movement geometry.
  """

  @limit 512
  @radius 0.30
  @protected %{min_x: -1.0, max_x: 1.0, min_z: -1.0, max_z: 9.0}

  def limit, do: @limit
  def protected_bounds, do: [@protected]

  def build(rows) when is_list(rows) and length(rows) <= @limit do
    result = Enum.reduce_while(rows, {:ok, %{}}, fn
      %{id: id, bounds: bounds} = row, {:ok, acc} when is_binary(id) and byte_size(id) > 0 ->
        if valid_instance_bounds?(row) and not Map.has_key?(acc, id) and
             not overlaps?(bounds, @protected) and
             Enum.all?(acc, fn {_, other} -> not overlaps?(bounds, other) end) do
          {:cont, {:ok, Map.put(acc, id, instance_box(row, bounds))}}
        else
          {:halt, {:error, :invalid_equipment_collision_snapshot}}
        end

      _, _ ->
        {:halt, {:error, :invalid_equipment_collision_snapshot}}
    end)

    with {:ok, index} <- result do
      solids = for row <- rows, piece <- Map.get(row, :pieces, []), box <- piece.solid,
        do: Map.merge(box, %{bottom: piece.y, top: piece.y + piece.height})
      {:ok, Enum.reduce(Enum.with_index(solids), index, fn {box, i}, acc ->
        Map.put(acc, {:structure, i}, box)
      end)}
    end
  end

  def build(_), do: {:error, :invalid_equipment_collision_snapshot}

  defp instance_box(%{kind: "territorial_claim", foundation: %{top_y: y}}, box),
    do: Map.merge(box, %{bottom: y, top: y + 1.2})
  defp instance_box(_, box), do: box

  defp valid_instance_bounds?(%{kind: "territorial_claim", bounds: b, x: x, z: z, territory: t} = row) do
    foundation = Map.get(row, :foundation)
    Core.World.Territory.valid_radius?(Core.World.Territory.grid_radius(row)) and
      Core.World.Territory.valid_bounds?(b) and t == Core.World.Territory.bounds(row) and
      Core.World.Territory.claimable?(t, []) and Core.World.Territory.contains?(t, b) and
      (is_nil(foundation) or
        (Core.World.ClaimFoundation.valid?(foundation, x, Map.get(row, :y), z) and
         Core.World.Territory.contains?(t, foundation.bounds))) and
      Core.World.ClaimFoundation.valid_extensions?(row)
  end
  defp valid_instance_bounds?(%{bounds: b}), do: valid_bounds?(b)

  def valid_bounds?(%{min_x: x0, max_x: x1, min_z: z0, max_z: z1})
      when is_number(x0) and is_number(x1) and is_number(z0) and is_number(z1) do
    x0 >= -60 and x1 <= 60 and z0 >= -60 and z1 <= 60 and x0 < x1 and z0 < z1
  end

  def valid_bounds?(_), do: false

  def overlaps?(a, b) do
    a.min_x <= b.max_x and a.max_x >= b.min_x and
      a.min_z <= b.max_z and a.max_z >= b.min_z
  end

  @doc "Conservative swept AABB, expanded by the same radius as static collision."
  def clear?(index, x, z, nx, nz, low \\ nil, high \\ nil) do
    swept = %{
      min_x: min(x, nx) - @radius,
      max_x: max(x, nx) + @radius,
      min_z: min(z, nz) - @radius,
      max_z: max(z, nz) + @radius
    }

    Enum.all?(index, fn {_, bounds} ->
      not overlaps?(swept, bounds) or
        (is_number(low) and is_number(high) and Map.has_key?(bounds, :bottom) and
          (bounds.top <= low + 0.000001 or bounds.bottom >= high))
    end)
  end
end
