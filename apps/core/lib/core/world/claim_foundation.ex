defmodule Core.World.ClaimFoundation do
  @moduledoc """
  A bounded grid of ground-supported granite columns. The first slab supports the
  console and establishes a shared top elevation for extensions. Structural colliders are
  derived separately from the attached pieces.
  """
  alias Core.World.Territory
  @max_half 2 * Territory.grid_radius() + 1
  @thickness 2.0
  @rise 0.15
  def thickness, do: @thickness
  def rise, do: @rise
  def bounds(x, z), do: %{min_x: x - 1.0, max_x: x + 1.0, min_z: z - 1.0, max_z: z + 1.0}

  def descriptor(x, z, top), do: %{bounds: bounds(x, z), top_y: top, thickness_m: @thickness}

  def valid?(%{bounds: b, top_y: top, thickness_m: @thickness}, x, y, z)
      when is_number(top) and is_number(x) and is_number(y) and is_number(z) do
    b == bounds(x, z) and top >= y + 0.015 and top <= y + @thickness + 1.0e-6
  end
  def valid?(_, _, _, _), do: false

  def key({i, j}), do: "#{i}:#{j}"
  def grid, do: grid(%{})
  def grid(row) do
    r = Territory.grid_radius(row)
    for i <- -r..r, j <- -r..r, do: {i, j}
  end

  def inside?(row, {i, j}) do
    r = Territory.grid_radius(row)
    is_integer(i) and is_integer(j) and abs(i) <= r and abs(j) <= r
  end

  def cell(%{x: x, z: z, yaw: yaw}, %{x: cx, z: cz} = claim)
      when is_number(x) and is_number(z) and is_number(yaw) do
    limit = 2 * Territory.grid_radius(claim) + 1.0e-6
    if yaw == 0.0 and abs(x - cx) <= limit and abs(z - cz) <= limit do
      i = round((x - cx) / 2)
      j = round((z - cz) / 2)
      if inside?(claim, {i, j}) and abs(x - (cx + 2 * i)) <= 1.0e-6 and
           abs(z - (cz + 2 * j)) <= 1.0e-6, do: {:ok, {i, j}}, else: {:error, :foundation_grid_required}
    else
      {:error, :foundation_grid_required}
    end
  end
  def cell(_, _), do: {:error, :foundation_grid_required}

  def proposal(claim, {i, j}), do: %{x: claim.x + 2.0 * i, z: claim.z + 2.0 * j, yaw: 0.0}
  def receipt(claim, {0, 0}), do: claim.foundation_request_key
  def receipt(claim, cell) do
    case Map.get(claim.foundation_tiles || %{}, key(cell)) do
      %{"key" => receipt, "blocks" => n} = record when n in 2..3 and map_size(record) == 2 -> receipt
      receipt when is_binary(receipt) -> receipt
      _ -> nil
    end
  end

  def blocks(_, {0, 0}), do: 1
  def blocks(claim, cell) do
    case Map.get(claim.foundation_tiles || %{}, key(cell)) do
      %{"blocks" => n} when n in 2..3 -> n
      _ -> 1
    end
  end

  # First column is embedded in the highest sampled ground. Extensions
  # fill the downhill gap with whole cubes, retaining the same walking plane.
  def column(claim, cell, high, low, lift) when is_integer(lift) and lift in -1..18 do
    first = cell == {0, 0}
    top = if first, do: high + @rise + lift * 0.10, else: claim.foundation_top_y
    cond do
      not first and lift != 0 -> {:error, :foundation_height_locked}
      not is_number(top) or high > top - 0.02 + 1.0e-6 -> {:error, :ground_above_floor}
      low < top - (if first, do: 2.0, else: 6.0) - 1.0e-6 -> {:error, :foundation_too_high}
      true ->
        count = max(1, ceil((top - low - 1.0e-6) / @thickness))
        pose = proposal(claim, cell)
        {:ok, %{descriptor(pose.x, pose.z, top) | thickness_m: count * @thickness}}
    end
  end
  def column(_, _, _, _, _), do: {:error, :invalid_foundation_height}
  def built_cells(claim), do: Enum.filter(grid(claim), &is_binary(receipt(claim, &1)))
  def adjacent?({i, j}, cells), do: Enum.any?(cells, fn {a, b} -> abs(i-a) + abs(j-b) == 1 end)
  def buildable(claim, cell) do
    cells = built_cells(claim)
    cond do
      not inside?(claim, cell) -> {:error, :foundation_grid_required}
      cell in cells -> {:error, :foundation_already_built}
      Map.has_key?(Map.get(claim, :pieces, %{}), Core.World.ClaimPiece.key(cell, "access")) ->
        {:error, :remove_approach_first}
      cell == {0, 0} and cells == [] -> :ok
      {0, 0} not in cells -> {:error, :claim_foundation_required}
      adjacent?(cell, cells) -> :ok
      true -> {:error, :foundation_needs_neighbor}
    end
  end

  @doc "Only remove a cell if the remaining grid stays anchored to its centre."
  def removable(claim, cell) do
    cells = built_cells(claim)
    remaining = List.delete(cells, cell)

    cond do
      cell not in cells -> {:error, :foundation_not_built}
      cell == {0, 0} and remaining != [] -> {:error, :foundation_supports_other_tiles}
      cell == {0, 0} -> :ok
      not connected?(List.delete(remaining, {0, 0}), [{0, 0}]) ->
        {:error, :foundation_supports_other_tiles}
      true -> :ok
    end
  end

  # Persisted cells are bounded, connected to the centre and cannot reuse a
  # receipt; coordinates and height are derived, never stored from the client.
  def extensions(claim) do
    tiles = claim.foundation_tiles || %{}
    cells = Enum.reject(built_cells(claim), &(&1 == {0, 0}))
    receipts = [claim.foundation_request_key | Enum.map(cells, &receipt(claim, &1))]
    if is_map(tiles) and map_size(tiles) == length(cells) and
         Enum.all?(tl(receipts), &(is_binary(&1) and byte_size(&1) in 1..128)) and
         (cells == [] or (is_number(claim.foundation_top_y) and is_binary(claim.foundation_request_key))) and
         length(Enum.uniq(receipts)) == length(receipts) and connected?(cells, [{0, 0}]) do
      {:ok, Enum.map(cells, fn {i, j} = cell ->
        pose = proposal(claim, cell)
        descriptor(pose.x, pose.z, claim.foundation_top_y) |> Map.merge(%{i: i, j: j, thickness_m: @thickness * blocks(claim, cell)})
      end)}
    else
      {:error, :invalid_foundation_grid}
    end
  end

  def connected?([], _), do: true
  def connected?(pending, placed) do
    {next, rest} = Enum.split_with(pending, &adjacent?(&1, placed))
    next != [] and connected?(rest, placed ++ next)
  end

  def valid_extensions?(%{foundation: foundation, x: x, z: z} = row) do
    tiles = Map.get(row, :foundation_tiles, [])
    side = 2 * Territory.grid_radius(row) + 1
    if is_list(tiles) and length(tiles) < side * side and Enum.all?(tiles, &is_map/1) do
      cells = Enum.map(tiles, fn t -> {Map.get(t, :i), Map.get(t, :j)} end)
      length(Enum.uniq(cells)) == length(cells) and Enum.all?(cells, &(inside?(row, &1) and &1 != {0, 0})) and
        connected?(cells, [{0, 0}]) and
        Enum.all?(tiles, fn t ->
          cell = {Map.get(t, :i), Map.get(t, :j)}
          if inside?(row, cell) and cell != {0, 0} and is_map(foundation) do
            {i, j} = cell
            Map.get(t, :bounds) == bounds(x + 2.0*i, z + 2.0*j) and Map.get(t, :top_y) == Map.get(foundation, :top_y) and
              Map.get(t, :thickness_m) in [2.0, 4.0, 6.0]
          else
            false
          end
        end)
    else
      false
    end
  end
  def valid_extensions?(row), do: Map.get(row, :foundation_tiles, []) == []

  def surfaces(row), do: List.wrap(Map.get(row, :foundation)) ++ Map.get(row, :foundation_tiles, [])
  def support(rows, x, z, previous_y \\ nil) do
    Enum.find_value(rows, fn
      %{kind: "territorial_claim", x: cx, z: cz} = row when abs(x-cx) <= @max_half and abs(z-cz) <= @max_half ->
        pieces = Map.get(row, :pieces, [])
        base = Core.World.ClaimPiece.approach(pieces, x, z) || Enum.find_value(surfaces(row), fn %{bounds: b, top_y: top} ->
          if x >= b.min_x and x <= b.max_x and z >= b.min_z and z <= b.max_z, do: top
        end)
        if is_number(base) do
          # A flight replaces only its own starting floor. Lower rooms
          # remain walkable when the first flight starts upstairs.
          {flights, decks} = Enum.reduce(pieces, {%{}, %{0 => base}}, fn
            %{socket: "flight"} = p, {fs, ds} when abs(x-p.x) < 1 and abs(z-p.z) < 1 ->
              t = (1 + (x-p.x)*p.dx + (z-p.z)*p.dz)/2
              {Map.put(fs, p.level, p.y + p.height*t), ds}
            %{blueprint: %{shape: "deck"}} = p, {fs, ds} when abs(x-p.x) <= 1 and abs(z-p.z) <= 1 ->
              {fs, Map.put(ds, p.level + 1, p.y + p.height)}
            _, acc -> acc
          end)
          decks |> Map.merge(flights) |> Map.values() |> Enum.min_by(&abs(&1 - (previous_y || base)))
        end
      _ -> nil
    end)
  end

  def grade_supported?(b, top, ground) do
    Enum.all?(for(i <- 0..8, j <- 0..8, do: {b.min_x + i/4, b.min_z + j/4}), fn {x, z} ->
      case ground.(x, z) do
        {:ok, y} when is_number(y) -> y >= top - @thickness - 1.0e-6 and y <= top - 0.02 + 1.0e-6
        _ -> false
      end
    end)
  end
end
