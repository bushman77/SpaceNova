defmodule Core.World.CompiledCollision do
  @moduledoc """
  Read an immutable SNC1 collision candidate derived from a compiled zone.
  Coordinates are east/up/south metres. Surface queries return candidate
  support heights, not movement authorization: roofs and floors still require
  authored semantics, and swept wall/door collision is not yet implemented.
  """
  @max_refs 3_000_000
  @max_coordinate 1_000_000

  def decode(
        <<"SNC1", 64::little-32, min_x::little-signed-32, min_z::little-signed-32, nx::little-32,
          nz::little-32, refs::little-32, digest::binary-size(32), rest::binary>>,
        digest
      )
      when nx in 1..512 and nz in 1..512 and refs in 1..@max_refs and
             abs(min_x) <= 15_625 and abs(min_z) <= 15_625 do
    cells = nx * nz
    table_bytes = (cells + 1) * 4

    if byte_size(rest) == table_bytes + refs * 36 do
      <<table::binary-size(table_bytes), triangles::binary>> = rest

      if offsets_valid?(table, refs) do
        {:ok,
         %{
           cell: 64,
           min_x: min_x,
           min_z: min_z,
           nx: nx,
           nz: nz,
           refs: refs,
           offsets: table,
           triangles: triangles,
           archive_sha256: digest
         }}
      else
        {:error, :invalid_collision_offsets}
      end
    else
      {:error, :invalid_collision_length}
    end
  end

  def decode(_, _), do: {:error, :invalid_collision_header}

  defp offsets_valid?(<<0::little-32, rest::binary>>, refs),
    do: offsets_valid?(rest, 0, refs)

  defp offsets_valid?(_, _), do: false
  defp offsets_valid?(<<>>, previous, refs), do: previous == refs

  defp offsets_valid?(<<next::little-32, rest::binary>>, previous, refs)
       when next >= previous and next <= refs,
       do: offsets_valid?(rest, next, refs)

  defp offsets_valid?(_, _, _), do: false

  @doc "Returns support candidates within an explicit vertical band (inclusive)."
  def support_heights(index, x, z, low_y, high_y)
      when is_number(x) and is_number(z) and is_number(low_y) and is_number(high_y) and
             abs(x) <= @max_coordinate and abs(z) <= @max_coordinate and
             abs(low_y) <= @max_coordinate and abs(high_y) <= @max_coordinate and
             low_y <= high_y do
    cx = floor(x / index.cell) - index.min_x
    cz = floor(z / index.cell) - index.min_z

    if cx < 0 or cz < 0 or cx >= index.nx or cz >= index.nz do
      {:ok, []}
    else
      cell = cz * index.nx + cx
      <<first::little-32, last::little-32>> = binary_part(index.offsets, cell * 4, 8)
      # A bounded immutable slice; query work is local to this cell.
      data = binary_part(index.triangles, first * 36, (last - first) * 36)
      heights(data, x, z, low_y, high_y, [])
    end
  end

  def support_heights(_, _, _, _, _), do: {:error, :invalid_support_query}

  defp heights(<<>>, _x, _z, _low, _high, result),
    do: {:ok, result |> Enum.uniq() |> Enum.sort()}

  defp heights(
         <<ax::little-float-32, ay::little-float-32, az::little-float-32, bx::little-float-32,
           by::little-float-32, bz::little-float-32, cx::little-float-32, cy::little-float-32,
           cz::little-float-32, rest::binary>>,
         x,
         z,
         low,
         high,
         result
       ) do
    if Enum.all?([ax, ay, az, bx, by, bz, cx, cy, cz], &(abs(&1) <= @max_coordinate)) do
      ux = bx - ax
      uy = by - ay
      uz = bz - az
      vx = cx - ax
      vy = cy - ay
      vz = cz - az
      det = ux * vz - uz * vx
      # Vertical/degenerate triangles are not support surfaces. Use the
      # geometric normal, not the smoothed visual vertex normals.
      normal_x = uy * vz - uz * vy
      normal_z = ux * vy - uy * vx

      result =
        if abs(det) > 1.0e-8 and
             normal_x * normal_x + normal_z * normal_z <= 0.64 * det * det do
          dx = x - ax
          dz = z - az
          u = (dx * vz - dz * vx) / det
          v = (ux * dz - uz * dx) / det
          y = ay + u * uy + v * vy

          if u >= -1.0e-7 and v >= -1.0e-7 and u + v <= 1.0000001 and
               y >= low and y <= high,
             do: [y | result],
             else: result
        else
          result
        end

      heights(rest, x, z, low, high, result)
    else
      {:error, :invalid_collision_coordinate}
    end
  end

  defp heights(_, _, _, _, _, _), do: {:error, :invalid_collision_triangle}
end
