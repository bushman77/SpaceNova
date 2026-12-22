defmodule Core.World.CompiledLocalIndex do
  @moduledoc """
  Hybrid exterior collision: retain the fine settlement index, and query
  immutable SNC1 64 m cells directly throughout the wider region.
  Uses the same triangle support and swept AABB rules as the desktop.
  """
  alias Core.World.GatewayBuildings
  @cell 4
  @extent 256.30
  @vertical_limit 10_000.0

  def build(index, sites \\ []) do
    %{near: build_near(index, sites), source: Map.delete(index, :without_trees),
      base: Map.get(index, :without_trees), hidden: MapSet.new()}
  end

  # Only decode cells touched by a build or survey. Keep the fine movement
  # index local, even for claims kilometres away from the settlement.
  defp trunks(%{base: nil}, _areas), do: %{}
  defp trunks(%{source: source, base: base}, areas) do
    # A touching trunk can extend one full diameter past the plot edge.
    cells = for b <- areas,
      z <- floor((b.min_z - 1.5) / source.cell)..floor((b.max_z + 1.5) / source.cell),
      x <- floor((b.min_x - 1.5) / source.cell)..floor((b.max_x + 1.5) / source.cell),
      into: MapSet.new(), do: {x, z}

    Enum.reduce(cells, %{}, fn {x, z}, acc ->
      static = MapSet.new(source_cell(base, x, z))
      Enum.reduce(source_cell(source, x, z), acc, fn tri, trees ->
        if MapSet.member?(static, tri), do: trees, else: add_trunk(tri, trees)
      end)
    end)
  end

  # Each Gateway trunk face is emitted as (A,B,A') and (B,B',A').
  # Recover the octagon centre from its directed lower edge. Match only
  # profile-added vertical faces, allowing for float32 rounding.
  defp add_trunk({_, _, _, _, low, high, ax, ay, az, ux, uy, uz, vx, vy, vz, _, false} = tri, acc)
       when abs(high - low - 3.5) < 0.002 do
    {x, z, dx, dz} = if abs(uy) < 0.001 and vy > 0 do
      {ax, az, ux, uz}
    else
      {ax + vx, az + vz, -vx, -vz}
    end
    k = (1 + :math.sqrt(2)) / 2
    cx = x + dx / 2 - dz * k
    cz = z + dz / 2 + dx * k
    radius = :math.sqrt(dx * dx + dz * dz) / (2 * :math.sin(:math.pi() / 8))
    if radius >= 0.349 and radius <= 0.701 and abs(ay - low) < 0.001 do
      Map.put(acc, tri, {cx, cz, radius})
    else
      acc
    end
  end
  defp add_trunk(_, acc), do: acc

  def clear_footprints(index, areas) do
    hidden = for {tri, {x, z, r}} <- trunks(index, areas),
      Core.World.ConstructionClearing.covered?(areas, x, z, r + 0.001), into: MapSet.new(), do: tri
    %{index | hidden: hidden}
  end

  defp build_near(index, sites) do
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

      Enum.reduce(unique, %{}, &insert(&1, &2, sites))
    end
  end

  defp collect(<<>>, set), do: set
  defp collect(<<triangle::binary-size(36), rest::binary>>, set) do
    collect(rest, MapSet.put(set, triangle))
  end

  defp triangle(
         <<ax::little-float-32, ay::little-float-32, az::little-float-32,
           bx::little-float-32, by::little-float-32, bz::little-float-32,
           cx::little-float-32, cy::little-float-32, cz::little-float-32>>
       ) do
    x0 = min(ax, min(bx, cx))
    x1 = max(ax, max(bx, cx))
    z0 = min(az, min(bz, cz))
    z1 = max(az, max(bz, cz))
    y0 = min(ay, min(by, cy))
    y1 = max(ay, max(by, cy))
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
    {x0, x1, z0, z1, y0, y1, ax, ay, az, ux, uy, uz, vx, vy, vz, det, support}
  end

  defp insert(raw, cells, sites) do
    {x0, x1, z0, z1, y0, y1, _, _, _, _, _, _, _, _, _, _, _} = tri = triangle(raw)
    if x1 < -@extent or x0 > @extent or z1 < -@extent or z0 > @extent or
         y1 < -@vertical_limit or y0 > @vertical_limit + 2.0 or
         (sites != [] and GatewayBuildings.panel?(tri, sites)) do
      cells
    else
      Enum.reduce(floor(max(-@extent, z0) / @cell)..floor(min(@extent, z1) / @cell), cells, fn z, acc ->
        Enum.reduce(floor(max(-@extent, x0) / @cell)..floor(min(@extent, x1) / @cell), acc, fn x, grid ->
          Map.update(grid, {x, z}, [tri], &[tri | &1])
        end)
      end)
    end
  end

  defp nearby?(x0,x1,z0,z1), do: x0 >= -@extent and x1 <= @extent and z0 >= -@extent and z1 <= @extent

  # The full archive already contains spatially indexed triangles. Do not
  # expand the entire region into millions of BEAM map entries.
  defp source_cell(index, x, z) do
    i = x - index.min_x
    j = z - index.min_z
    if i < 0 or j < 0 or i >= index.nx or j >= index.nz do
      []
    else
      cell = j * index.nx + i
      <<first::little-32, last::little-32>> = binary_part(index.offsets, cell * 4, 8)
      raw = binary_part(index.triangles, first * 36, (last - first) * 36)
      for <<bytes::binary-size(36) <- raw>>, do: triangle(bytes)
    end
  end

  defp candidates(%{near: near, source: source}, x0, x1, z0, z1) do
    if nearby?(x0,x1,z0,z1) do
      for z <- floor(z0 / @cell)..floor(z1 / @cell),
          x <- floor(x0 / @cell)..floor(x1 / @cell),
          tri <- Map.get(near, {x,z}, []), do: tri
    else
      for z <- floor(z0 / source.cell)..floor(z1 / source.cell),
          x <- floor(x0 / source.cell)..floor(x1 / source.cell),
          tri <- source_cell(source,x,z), do: tri
    end
  end

  def ground(index, x, z) do
    index
    |> candidates(x, x, z, z)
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
  # A 20 cm floor stored as float32 can decode to 0.20000000298.
  defp preferred?(y, best) when abs(y) <= 0.200001 and abs(best) <= 0.200001, do: y > best
  defp preferred?(y, best), do: abs(y) < abs(best) or (abs(y) == abs(best) and y > best)

  def clear?(index, x0, x1, z0, z1, low, high, clearing \\ false) do
    ignored = if clearing do
      trunks(index, [%{min_x: x0, max_x: x1, min_z: z0, max_z: z1}])
    else
      %{}
    end
    Enum.all?(candidates(index,x0,x1,z0,z1), fn {a, b, c, d, e, f, ax, ay, az, ux, uy, uz, vx, vy, vz, _, support} = tri ->
          # A sloped terrain triangle may have a large AABB. Clip the actual
          # triangle against the swept body box, not just its global bounds.
          # Extra sole clearance applies only to walkable support triangles.
          floor = if support, do: low + 0.25, else: low
          MapSet.member?(index.hidden, tri) or Map.has_key?(ignored, tri) or
            b < x0 or a > x1 or d < z0 or c > z1 or f < floor or e > high or
            not intersects?([{ax, ay, az}, {ax + ux, ay + uy, az + uz},
              {ax + vx, ay + vy, az + vz}], x0, x1, floor, high, z0, z1)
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
