defmodule Core.World.CompiledSurface do
  @moduledoc """
  Explicit development commissioning of a flat exterior test footprint.
  No legacy terrain or wall geometry is consulted while commissioned.
  Not a published zone, multi-level solver, or moving-door implementation.
  """
  alias Core.World.CompiledCollision
  @key {__MODULE__, :active}
  @half 60.0
  @radius 0.30
  @height 1.8

  def current, do: :persistent_term.get(@key, nil)
  def active?, do: current() != nil
  def clear, do: :persistent_term.erase(@key)

  def commission(%{manifest: %{"region_id" => "sol:surface:earth:arrival_site",
                              "archive" => %{"sha256" => sha}}, collision: index}) do
    candidate = %{index: index, id: "eqg:" <> sha}
    if valid?(candidate, 0.0, 8.0) and valid?(candidate, 0.0, 0.0) do
      :persistent_term.put(@key, candidate)
      :ok
    else
      {:error, :compiled_spawn_or_return_unavailable}
    end
  end
  def commission(_), do: {:error, :invalid_compiled_surface}

  def id, do: current().id
  def half, do: @half
  def ground(x, z), do: ground(current(), x, z)
  def ground(%{index: index}, x, z) when is_number(x) and is_number(z) and
                                        abs(x) <= @half and abs(z) <= @half do
    case CompiledCollision.support_heights(index, x, z, -0.20, 0.20) do
      {:ok, [_ | _] = values} -> {:ok, Enum.max(values)}
      _ -> {:error, :unsupported_ground}
    end
  end
  def ground(_, _, _), do: {:error, :unsupported_ground}

  def valid?(x, z), do: valid?(current(), x, z)
  def valid?(candidate, x, z) do
    with {:ok, y} <- ground(candidate, x, z) do
      clear_box?(candidate.index, x, z, x, z, y + 0.22, y + @height)
    else
      _ -> false
    end
  end

  def clear_step?(x, z, nx, nz) do
    candidate = current()
    with {:ok, y} <- ground(candidate, x, z),
         {:ok, ny} <- ground(candidate, nx, nz),
         true <- abs(ny - y) <= 0.20 do
      clear_box?(candidate.index, x, z, nx, nz, min(y, ny) + 0.22, max(y, ny) + @height)
    else
      _ -> false
    end
  end


  @doc "Validate a client-calculated path using server-clock movement credit."
  def accept_path(pose, %{"zone" => zone, "seq" => seq, "path" => path,
                          "yaw" => yaw, "pitch" => pitch}, now)
      when is_integer(seq) and seq > 0 and seq <= 9_007_199_254_740_991 and
             is_list(path) and length(path) <= 48 and is_number(yaw) and
             is_number(pitch) and abs(yaw) <= 3.142 and abs(pitch) <= 1.554 and
             is_integer(now) do
    last = Map.get(pose, :compiled_seq, 0)
    previous = Map.get(pose, :compiled_at_ms, now)
    credit = min(3.7, Map.get(pose, :compiled_credit, 0.55) +
                        max(0, now - previous) * 0.0037)

    with true <- active?() and zone == id() and seq > last,
         {:ok, x, z, remaining} <- validate_path(path, pose.x, pose.z, credit) do
      {:ok, Map.merge(pose, %{x: x, z: z, yaw: yaw, pitch: pitch,
                            compiled_seq: seq, compiled_at_ms: now,
                            compiled_credit: remaining})}
    else
      _ -> {:error, :invalid_compiled_path}
    end
  end

  def accept_path(_, _, _), do: {:error, :invalid_compiled_path}

  defp validate_path([], x, z, credit), do: {:ok, x, z, credit}
  defp validate_path([[nx, nz] | rest], x, z, credit)
       when is_number(nx) and is_number(nz) and abs(nx) <= @half and abs(nz) <= @half do
    distance = :math.sqrt((nx - x) * (nx - x) + (nz - z) * (nz - z))
    if distance <= 0.181 and distance <= credit + 1.0e-8 and
         clear_step?(x, z, nx, nz) do
      validate_path(rest, nx, nz, max(0.0, credit - distance))
    else
      {:error, :invalid_compiled_step}
    end
  end
  defp validate_path(_, _, _, _), do: {:error, :invalid_compiled_step}

  # Conservative swept expanded AABB vs triangle AABBs. False positives
  # are acceptable in this test mode; do not treat this as exact capsule collision.
  defp clear_box?(index, x, z, nx, nz, low, high) do
    x0 = min(x, nx) - @radius
    x1 = max(x, nx) + @radius
    z0 = min(z, nz) - @radius
    z1 = max(z, nz) + @radius
    a = floor(x0 / index.cell) - index.min_x
    b = floor(x1 / index.cell) - index.min_x
    c = floor(z0 / index.cell) - index.min_z
    d = floor(z1 / index.cell) - index.min_z

    a >= 0 and c >= 0 and b < index.nx and d < index.nz and
      Enum.all?(c..d, fn cz ->
        Enum.all?(a..b, fn cx ->
          cell = cz * index.nx + cx
          <<first::little-32, last::little-32>> = binary_part(index.offsets, cell * 4, 8)
          data = binary_part(index.triangles, first * 36, (last - first) * 36)
          clear_triangles?(data, {x0, x1, z0, z1, low, high})
        end)
      end)
  end

  defp clear_triangles?(<<>>, _), do: true
  defp clear_triangles?(
         <<ax::little-float-32, ay::little-float-32, az::little-float-32,
           bx::little-float-32, by::little-float-32, bz::little-float-32,
           cx::little-float-32, cy::little-float-32, cz::little-float-32, rest::binary>>,
         {x0, x1, z0, z1, low, high} = bounds
       ) do
    finite = Enum.all?([ax, ay, az, bx, by, bz, cx, cy, cz], &(abs(&1) <= 1_000_000))
    outside = max(ax, max(bx, cx)) < x0 or min(ax, min(bx, cx)) > x1 or
              max(az, max(bz, cz)) < z0 or min(az, min(bz, cz)) > z1 or
              max(ay, max(by, cy)) < low or min(ay, min(by, cy)) > high
    finite and outside and clear_triangles?(rest, bounds)
  end
  defp clear_triangles?(_, _), do: false
end
