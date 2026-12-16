defmodule Core.World.ResourceCollision do
  @moduledoc """
  Per-pilot, revision-scoped deposit collision. Use only the server-issued
  resource snapshot; loose hand pickups and depleted deposits are not solid.
  The horizontal swept circle uses the same 30 cm player body radius as
  compiled movement. A player overlapped by a respawn may move outward.
  """
  @player_radius 0.30
  @epsilon 1.0e-9

  def from_nodes(nodes) when is_list(nodes) do
    nodes
    |> Enum.take(64)
    |> Enum.flat_map(fn
      %{id: id, generation: generation, x: x, z: z, shape: "deposit",
        method: "cut", collision_radius: radius}
      when is_binary(id) and is_integer(generation) and generation >= 0 and
             is_number(x) and is_number(z) and abs(x) <= 8_000 and abs(z) <= 8_000 and
             is_number(radius) and radius > 0 and radius <= 2 ->
        [%{id: id, generation: generation, x: x, z: z, radius: radius}]

      _ ->
        []
    end)
  end

  def from_nodes(_), do: []

  def remove(colliders, id, generation),
    do: Enum.reject(colliders, &(&1.id == id and &1.generation == generation))

  def clear?(colliders, x, z, nx, nz) do
    dx = nx - x
    dz = nz - z
    length_squared = dx * dx + dz * dz

    length_squared == 0 or
      Enum.all?(colliders, fn %{x: cx, z: cz, radius: radius} ->
        rx = x - cx
        rz = z - cz
        start_squared = rx * rx + rz * rz
        limit = (radius + @player_radius) * (radius + @player_radius)
        dot = rx * dx + rz * dz

        if start_squared < limit - @epsilon do
          # A deposit may respawn around a standing avatar. Never trap them
          # inside it, but forbid moving deeper or across its centre.
          dot >= -@epsilon and
            (rx + dx) * (rx + dx) + (rz + dz) * (rz + dz) > start_squared
        else
          t = max(0.0, min(1.0, -dot / length_squared))
          near_x = rx + t * dx
          near_z = rz + t * dz
          near_x * near_x + near_z * near_z >= limit - @epsilon
        end
      end)
  end
end
