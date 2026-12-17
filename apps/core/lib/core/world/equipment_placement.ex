defmodule Core.World.EquipmentPlacement do
  @moduledoc """
  Conservative candidate placement in a commissioned local surface. Coordinates
  are east/up/south metres and yaw is in radians about +Y. Terrain callbacks
  and actor facts belong to the authoritative world, not to the client.
  No claim ownership, live collision or placement permission is granted here.
  """

  @reach 4.0
  @relief 0.10
  @sample_step 0.25

  def validate(
        %{"collision" => %{"size_m" => [w, h, d]}, "interaction" => interaction},
        %{x: x, z: z, yaw: yaw},
        %{x: px, z: pz},
        existing,
        %{ground: ground, clear: clear} = terrain
      )
      when is_number(x) and is_number(z) and is_number(yaw) and is_number(px) and
             is_number(pz) and is_number(w) and is_number(h) and is_number(d) and
             is_list(existing) and is_function(ground, 2) and is_function(clear, 2) do
    half = Map.get(terrain, :half, 60.0)
    relief = Map.get(terrain, :relief, @relief)
    with true <- is_number(relief) and relief >= @relief and relief <= 0.23,
         true <- abs(x) <= half and abs(z) <= half and abs(px) <= half and abs(pz) <= half,
         true <- abs(yaw) <= :math.pi(),
         true <- w >= 0.05 and w <= 30 and h >= 0.05 and h <= 30 and d >= 0.05 and d <= 30,
         true <- distance(x, z, px, pz) <= @reach,
         bounds = bounds(x, z, yaw, w, d),
         true <- inside?(bounds, half),
         true <- not contains?(bounds, px, pz, 0.30),
         true <- Enum.all?(existing, &(not overlaps?(bounds, &1))),
         {:ok, y, low} <- foundation(bounds, ground, relief),
         true <- clear.(bounds, {y, y + h}),
         {:ok, anchor} <- interaction_point(interaction, x, y, z, yaw),
         {:ok, anchor_y} <- ground.(anchor.x, anchor.z),
         true <- abs(anchor_y - y) <= relief do
      {:ok, %{x: x, y: y, z: z, yaw: yaw, bounds: bounds, interaction: anchor, terrain_low: low}}
    else
      {:error, _} = error -> error
      _ -> {:error, :placement_blocked}
    end
  end

  def validate(_, _, _, _, _), do: {:error, :invalid_placement}

  defp distance(x, z, px, pz), do: :math.sqrt((x - px) ** 2 + (z - pz) ** 2)

  # Conservative AABB of the rotated box: rejection of some valid angled
  # arrangements is intentional until an exact narrow-phase exists.
  defp bounds(x, z, yaw, w, d) do
    c = abs(:math.cos(yaw))
    s = abs(:math.sin(yaw))
    hx = (w * c + d * s) / 2
    hz = (w * s + d * c) / 2
    %{min_x: x - hx, max_x: x + hx, min_z: z - hz, max_z: z + hz}
  end

  defp inside?(b, half) do
    b.min_x >= -half and b.max_x <= half and b.min_z >= -half and b.max_z <= half
  end

  defp contains?(b, x, z, padding) do
    x >= b.min_x - padding and x <= b.max_x + padding and
      z >= b.min_z - padding and z <= b.max_z + padding
  end

  defp overlaps?(a, %{min_x: x0, max_x: x1, min_z: z0, max_z: z1})
       when is_number(x0) and is_number(x1) and is_number(z0) and is_number(z1) do
    a.min_x <= x1 and a.max_x >= x0 and a.min_z <= z1 and a.max_z >= z0
  end

  defp overlaps?(_, _), do: true

  defp foundation(b, ground, relief) do
    nx = max(1, ceil((b.max_x - b.min_x) / @sample_step))
    nz = max(1, ceil((b.max_z - b.min_z) / @sample_step))

    points =
      for i <- 0..nx, j <- 0..nz do
        {b.min_x + (b.max_x - b.min_x) * i / nx,
         b.min_z + (b.max_z - b.min_z) * j / nz}
      end

    Enum.reduce_while(points, {:ok, nil, nil}, fn {x, z}, {:ok, low, high} ->
      case ground.(x, z) do
        {:ok, y} when is_number(y) ->
          lo = if is_nil(low), do: y, else: min(low, y)
          hi = if is_nil(high), do: y, else: max(high, y)

          if hi - lo <= relief + 1.0e-8,
            do: {:cont, {:ok, lo, hi}},
            else: {:halt, {:error, :uneven_foundation}}

        _ ->
          {:halt, {:error, :unsupported_ground}}
      end
    end)
    |> case do
      {:ok, low, high} -> {:ok, high, low}
      error -> error
    end
  end

  defp interaction_point(%{"position_m" => [ax, ay, az], "radius_m" => radius}, x, y, z, yaw)
       when is_number(ax) and is_number(ay) and is_number(az) and is_number(radius) and
              radius > 0 do
    c = :math.cos(yaw)
    s = :math.sin(yaw)
    {:ok, %{x: x + c * ax + s * az, y: y + ay, z: z - s * ax + c * az, radius_m: radius}}
  end

  defp interaction_point(_, _, _, _, _), do: {:error, :invalid_interaction}
end
