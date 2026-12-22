defmodule Core.World.CompiledSurface do
  @moduledoc """
  Explicit development commissioning of the 16 km exterior region.
  No legacy terrain or wall geometry is consulted while commissioned.
  Stacked walking surfaces use the last accepted server elevation.
  """
  alias Core.World.{ClaimFoundation, ConstructionClearing, CompiledLocalIndex, EquipmentCollision, ResourceCollision}
  @key {__MODULE__, :active}
  @half 8_000.0
  @radius 0.30
  @height 1.8

  def current, do: :persistent_term.get(@key, nil)
  def active?, do: current() != nil
  def clear, do: :persistent_term.erase(@key)

  def commission(%{manifest: %{"region_id" => "sol:surface:earth:arrival_site",
                              "archive" => %{"sha256" => sha}}, collision: index} = zone) do
    sites = Core.World.GatewayBuildings.sites(sha)
    candidate = %{index: CompiledLocalIndex.build(index, sites), id: "eqg:" <> sha, equipment: %{}, equipment_instances: [], footprints: [], recovering: %{},
      resource_habitats: Map.get(zone,:resource_habitats,%{})}
    if valid?(candidate, 0.0, 8.0) and valid?(candidate, 0.0, 0.0) do
      :persistent_term.put(@key, Map.put(candidate, :gateway_posts, gateway_posts(candidate, sites)))
      :ok
    else
      {:error, :compiled_spawn_or_return_unavailable}
    end
  end
  def commission(_), do: {:error, :invalid_compiled_surface}

  # Trace each approach from spawn through the actual opening at commissioning.
  # Never advertise an unreachable contact. Keep the original return service
  # available at the pad when a revision has no surveyed terminal.
  defp gateway_posts(candidate, sites) do
    for {id, door_x, _, _, road_z, {x, z}} <- sites,
        route = [{0.0, road_z}, {door_x, road_z}, {door_x, z}, {x, z}],
        {:ok, y} <- [walk_route(candidate, route)],
        into: %{},
        do: {id, %{x: x, z: z, ground_y: y, talk_radius: 2.5}}
  end

  defp walk_route(candidate, route) do
    Enum.reduce_while(route, {0.0, 8.0, nil}, fn {nx, nz}, {x, z, y} ->
      count = max(1, ceil(max(abs(nx - x), abs(nz - z)) / 0.15))

      Enum.reduce_while(1..count, {x, z, y}, fn n, {px, pz, py} ->
        tx = x + (nx - x) * n / count
        tz = z + (nz - z) * n / count

        case step(candidate, px, pz, tx, tz, py) do
          {:ok, ty} -> {:cont, {tx, tz, ty}}
          :blocked -> {:halt, :blocked}
        end
      end)
      |> case do
        :blocked -> {:halt, :blocked}
        pose -> {:cont, pose}
      end
    end)
    |> case do
      :blocked -> :blocked
      {_, _, y} -> {:ok, y}
    end
  end

  @doc """
  Install a complete equipment collision snapshot before startup or from a
  serialized MapServer placement callback. Failure preserves the old snapshot.
  """
  def restore_equipment(revision, rows) do
    with {:ok, updated} <- prepare_equipment(revision, rows) do
      :persistent_term.put(@key, updated)
      :ok
    end
  end

  @doc "Validate a full candidate snapshot without mutating live collision."
  def prepare_equipment(revision, rows) do
    with %{id: ^revision} = candidate <- current(),
         {:ok, equipment} <- EquipmentCollision.build(rows),
         areas = ConstructionClearing.footprints(rows),
         pending = ConstructionClearing.change(candidate.footprints, areas, candidate.recovering, System.monotonic_time(:millisecond)),
         index = CompiledLocalIndex.clear_footprints(candidate.index, areas ++ Map.keys(pending)),
         updated = %{candidate | equipment: equipment, equipment_instances: Enum.sort_by(rows, & &1.id),
           footprints: areas, recovering: pending, index: index},
         true <- valid?(updated, 0.0, 8.0) and valid?(updated, 0.0, 0.0) do
      {:ok, updated}
    else
      {:error, _} = error -> error
      _ -> {:error, :equipment_collision_revision_unavailable}
    end
  end

  def suppressed?(x, z, radius) do
    case current() do
      %{footprints: areas, recovering: pending} ->
        ConstructionClearing.covered?(areas, x, z, radius) or
          ConstructionClearing.covered?(Map.keys(pending), x, z, radius)
      _ -> false
    end
  end

  # Called in the serialized map snapshot callback. No independent timers
  # can overwrite a more recent commission or restore a tree around a pilot.
  def regrow(%{pilot: %{x: x, z: z}, surface_revision: revision} = facts) do
    case current() do
      %{id: ^revision, recovering: pending} = surface when map_size(pending) > 0 ->
        own = %{min_x: x - 0.3, max_x: x + 0.3, min_z: z - 0.3, max_z: z + 0.3}
        remaining = ConstructionClearing.expire(pending, System.monotonic_time(:millisecond),
          [own | Map.get(facts, :occupied_bounds, [])])
        if remaining != pending do
          index = CompiledLocalIndex.clear_footprints(surface.index, surface.footprints ++ Map.keys(remaining))
          :persistent_term.put(@key, %{surface | index: index, recovering: remaining})
        end
      _ -> :ok
    end
  end
  def regrow(_), do: :ok

  @doc "Read the same immutable revision-scoped snapshot used by movement."
  def equipment_snapshot(revision) do
    case current() do
      %{id: ^revision, equipment_instances: instances, recovering: pending} ->
        {:ok, %{surface_revision: revision, instances: instances, recovering: Map.keys(pending),
          protected_bounds: EquipmentCollision.protected_bounds()}}
      _ ->
        {:error, :equipment_collision_revision_unavailable}
    end
  end

  def equipment_bounds do
    case current() do
      nil -> %{}
      candidate -> Map.get(candidate, :equipment, %{})
    end
  end

  def id, do: current().id
  def half, do: @half
  def ground(x, z), do: ground(current(), x, z)
  def ground(%{index: index}, x, z) when is_number(x) and is_number(z) and
                                        abs(x) <= @half and abs(z) <= @half do
    case CompiledLocalIndex.ground(index, x, z) do
      nil -> {:error, :unsupported_ground}
      y -> {:ok, y}
    end
  end
  def ground(_, _, _), do: {:error, :unsupported_ground}

  @doc """
  The default retains the original settlement survey constraints. The territory
  profile allows local wilderness ground elevations for starter claim consoles
  and owned construction surveys, including the claim-centred foundation grid.
  """
  def equipment_candidate(revision, profile \\ :settlement) do
    case current() do
      %{id: ^revision, index: index} = candidate ->
        {:ok,
         %{
           half: if(profile in [:territory, :clearing], do: Core.World.Territory.half(), else: 60.0),
           ground: fn x, z -> ground(candidate, x, z) end,
           clear: fn b, {low, high} ->
             (profile in [:territory, :clearing] or (low >= -0.2 and high <= 2.0)) and
               CompiledLocalIndex.clear?(
                 index, b.min_x, b.max_x, b.min_z, b.max_z,
                 min(high, low + 0.22), high, profile == :clearing
               )
           end
         }}

      _ ->
        {:error, :compiled_surface_unavailable}
    end
  end

  # Terrain remains unchanged for resource placement and construction surveys.
  # Select the nearest supported floor using the last accepted elevation.
  def walking_ground(x, z), do: walking_ground(current(), x, z)
  def walking_ground(candidate, x, z), do: walking_ground(candidate, x, z, nil)
  def walking_ground(candidate, x, z, previous_y) do
    with {:ok, y, _} <- walking_surface(candidate, x, z, previous_y), do: {:ok, y}
  end

  defp walking_surface(candidate, x, z, previous_y) do
    with {:ok, y} <- ground(candidate, x, z) do
      case ClaimFoundation.support(Map.get(candidate, :equipment_instances, []), x, z, previous_y) do
        nil -> {:ok, y, false}
        top -> {:ok, max(y, top), true}
      end
    end
  end

  def valid?(x, z), do: valid?(current(), x, z)
  def valid?(candidate, x, z), do: valid?(candidate, x, z, nil)
  def valid?(candidate, x, z, previous_y) do
    with {:ok, y} <- walking_ground(candidate, x, z, previous_y) do
      clear_box?(candidate.index, x, z, x, z, y + 0.22, y + @height) and
        EquipmentCollision.clear?(Map.get(candidate, :equipment, %{}), x, z, x, z, y, y + @height)
    else
      _ -> false
    end
  end

  def clear_step?(x, z, nx, nz) do
    match?({:ok, _}, step(current(), x, z, nx, nz, nil))
  end

  def step(candidate, x, z, nx, nz, previous_y) do
    with {:ok, y, built} <- walking_surface(candidate, x, z, previous_y),
         {:ok, ny, next_built} <- walking_surface(candidate, nx, nz, y),
         limit = if(built or next_built, do: 0.30, else: 0.20),
         true <- abs(ny - y) <= limit + 1.0e-6,
         true <- clear_box?(candidate.index, x, z, nx, nz, min(y, ny) + 0.22, max(y, ny) + @height),
         true <- EquipmentCollision.clear?(Map.get(candidate, :equipment, %{}), x, z, nx, nz,
           min(y, ny), max(y, ny) + @height) do
      {:ok, ny}
    else
      _ -> :blocked
    end
  end

  @doc "Validate a client-calculated path using server-clock movement credit."
  def accept_path(pose, input, now, colliders \\ [])

  def accept_path(pose, %{"zone" => zone, "seq" => seq, "path" => path,
                          "yaw" => yaw, "pitch" => pitch}, now, colliders)
      when is_integer(seq) and seq > 0 and seq <= 9_007_199_254_740_991 and
             is_list(path) and length(path) <= 48 and is_number(yaw) and
             is_number(pitch) and abs(yaw) <= 3.142 and abs(pitch) <= 1.554 and
             is_integer(now) do
    last = Map.get(pose, :compiled_seq, 0)
    previous = Map.get(pose, :compiled_at_ms, now)
    credit = min(3.7, Map.get(pose, :compiled_credit, 1.8) +
                        max(0, now - previous) * 0.0037)

    with true <- active?() and zone == id() and seq > last,
         {:ok, start_y} <- walking_ground(current(), pose.x, pose.z, Map.get(pose, :walk_y)),
         {:ok, x, z, y, remaining} <- validate_path(path, pose.x, pose.z, start_y, credit, colliders) do
      {:ok, Map.merge(pose, %{x: x, z: z, walk_y: y, yaw: yaw, pitch: pitch,
                            compiled_seq: seq, compiled_at_ms: now,
                            compiled_credit: remaining})}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :invalid_compiled_path}
    end
  end

  def accept_path(_, _, _, _), do: {:error, :invalid_compiled_path}

  defp validate_path([], x, z, y, credit, _colliders), do: {:ok, x, z, y, credit}
  defp validate_path([[nx, nz] | rest], x, z, y, credit, colliders)
       when is_number(nx) and is_number(nz) and abs(nx) <= @half and abs(nz) <= @half do
    distance = :math.sqrt((nx - x) * (nx - x) + (nz - z) * (nz - z))
    cond do
      distance > 0.181 -> {:error, :compiled_step_too_long}
      distance > credit + 1.0e-8 -> {:error, :compiled_credit_wait}
      not ResourceCollision.clear?(colliders, x, z, nx, nz) -> {:error, :compiled_collision_blocked}
      true ->
        case step(current(), x, z, nx, nz, y) do
          {:ok, ny} -> validate_path(rest, nx, nz, ny, max(0.0, credit - distance), colliders)
          _ -> {:error, :compiled_collision_blocked}
        end
    end
  end
  defp validate_path(_, _, _, _, _, _), do: {:error, :invalid_compiled_step}

  # Conservative swept body box vs clipped triangles; not exact capsule collision.
  defp clear_box?(index, x, z, nx, nz, low, high) do
    x0 = min(x, nx) - @radius
    x1 = max(x, nx) + @radius
    z0 = min(z, nz) - @radius
    z1 = max(z, nz) + @radius
    CompiledLocalIndex.clear?(index, x0, x1, z0, z1, low, high)
  end
end
