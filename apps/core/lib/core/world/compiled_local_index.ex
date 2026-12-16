defmodule Core.World.CompiledLocalIndex do
  @moduledoc """
  Commission-time acceleration of SNC1 for a bounded exterior region.
  Uses the same triangle support and swept AABB rules as the desktop.
  """
  @cell 4
  @extent 256.30
  @vertical_limit 256.0

  def build(index) do
    a = max(0, floor(-@extent / index.cell) - index.min_x)
    b = min(index.nx - 1, floor(@extent / index.cell) - index.min_x)
    c = max(0, floor(-@extent / index.cell) - index.min_z)
    d = min(index.nz - 1, floor(@extent / index.cell) - index.min_z)

    if a > b or c > d do
      %{}
    else
      unique =
        Enum.reduce(c..d, MapSet.new(), fn z, acc ->
          Enum.reduce(a..b, acc, fn x, set ->
            cell = z * index.nx + x
            <<first::little-32, last::little-32>> = binary_part(index.offsets, cell * 4, 8)
            data = binary_part(index.triangles, first * 36, (last - first) * 36)
            collect(data, set)
          end)
        end)

      Enum.reduce(unique, %{}, &insert/2)
    end
  end

  defp collect(<<>>, set), do: set
  defp collect(<<triangle::binary-size(36), rest::binary>>, set) do
    collect(rest, MapSet.put(set, triangle))
  end

  defp insert(
         <<ax::little-float-32, ay::little-float-32, az::little-float-32,
           bx::little-float-32, by::little-float-32, bz::little-float-32,
           cx::little-float-32, cy::little-float-32, cz::little-float-32>>,
         cells
       ) do
    x0 = min(ax, min(bx, cx))
    x1 = max(ax, max(bx, cx))
    z0 = min(az, min(bz, cz))
    z1 = max(az, max(bz, cz))
    y0 = min(ay, min(by, cy))
    y1 = max(ay, max(by, cy))

    if x1 < -@extent or x0 > @extent or z1 < -@extent or z0 > @extent or
         y1 < -@vertical_limit or y0 > @vertical_limit + 2.0 do
      cells
    else
      ux = bx - ax
      uy = by - ay
      uz = bz - az
      vx = cx - ax
      vy = cy - ay
      vz = cz - az
      det = ux * vz - uz * vx
      nx = uy * vz - uz * vy
      nz = ux * vy - uy * vx
      support = abs(det) > 1.0e-8 and nx * nx + nz * nz <= 0.64 * det * det
      tri = {x0, x1, z0, z1, y0, y1, ax, ay, az, ux, uy, uz, vx, vy, vz, det, support}

      Enum.reduce(floor(max(-@extent, z0) / @cell)..floor(min(@extent, z1) / @cell), cells, fn z, acc ->
        Enum.reduce(floor(max(-@extent, x0) / @cell)..floor(min(@extent, x1) / @cell), acc, fn x, grid ->
          Map.update(grid, {x, z}, [tri], &[tri | &1])
        end)
      end)
    end
  end

  defp insert(_, _), do: raise(ArgumentError, "invalid compiled triangle")

  def ground(cells, x, z) do
    cells
    |> Map.get({floor(x / @cell), floor(z / @cell)}, [])
    |> Enum.reduce(nil, fn
      {x0, x1, z0, z1, _, _, ax, ay, az, ux, uy, uz, vx, vy, vz, det, true}, best
      when x >= x0 - 1.0e-7 and x <= x1 + 1.0e-7 and z >= z0 - 1.0e-7 and z <= z1 + 1.0e-7 ->
        dx = x - ax
        dz = z - az
        u = (dx * vz - dz * vx) / det
        v = (ux * dz - uz * dx) / det
        y = ay + u * uy + v * vy
        if u >= -1.0e-7 and v >= -1.0e-7 and u + v <= 1.0000001 and
             abs(y) <= @vertical_limit and preferred?(y, best),
          do: y,
          else: best
      _, best -> best
    end)
  end

  # Prefer the original graded datum band, then the support closest to that
  # datum. Exterior-only: this deliberately does not implement stairs or
  # layered indoor floors.
  defp preferred?(_y, nil), do: true
  defp preferred?(y, best) when abs(y) <= 0.2 and abs(best) <= 0.2, do: y > best
  defp preferred?(y, best), do: abs(y) < abs(best) or (abs(y) == abs(best) and y > best)

  def clear?(cells, x0, x1, z0, z1, low, high) do
    Enum.all?(floor(z0 / @cell)..floor(z1 / @cell), fn z ->
      Enum.all?(floor(x0 / @cell)..floor(x1 / @cell), fn x ->
        Enum.all?(Map.get(cells, {x, z}, []), fn {a, b, c, d, e, f, ax, ay, az, ux, uy, uz, vx, vy, vz, _, support} ->
          # A sloped terrain triangle may have a large AABB. Clip the actual
          # triangle against the swept body box, not just its global bounds.
          # Extra sole clearance applies only to walkable support triangles.
          floor = if support, do: low + 0.25, else: low
          b < x0 or a > x1 or d < z0 or c > z1 or f < floor or e > high or
            not intersects?([{ax, ay, az}, {ax + ux, ay + uy, az + uz},
              {ax + vx, ay + vy, az + vz}], x0, x1, floor, high, z0, z1)
        end)
      end)
    end)
  end
  defp intersects?(points, x0, x1, y0, y1, z0, z1) do
    Enum.reduce_while([{0, x0, 1}, {0, x1, -1}, {1, y0, 1}, {1, y1, -1},
                      {2, z0, 1}, {2, z1, -1}], points, fn {axis, bound, sign}, polygon ->
      case clip(polygon, axis, bound, sign) do
        [] -> {:halt, []}
        next -> {:cont, next}
      end
    end) != []
  end

  defp clip([], _, _, _), do: []
  defp clip(points, axis, bound, sign) do
    {_, result} = Enum.reduce(points, {List.last(points), []}, fn current, {previous, acc} ->
      a = (elem(previous, axis) - bound) * sign
      b = (elem(current, axis) - bound) * sign
      acc =
        if (a >= 0) != (b >= 0) do
          t = a / (a - b)
          point = for i <- 0..2, do: elem(previous, i) + t * (elem(current, i) - elem(previous, i))
          [List.to_tuple(point) | acc]
        else
          acc
        end
      {current, if(b >= 0, do: [current | acc], else: acc)}
    end)
    Enum.reverse(result)
  end
end
