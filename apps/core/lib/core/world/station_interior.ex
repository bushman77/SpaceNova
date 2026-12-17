defmodule Core.World.StationInterior do
  @moduledoc """
  Server-authoritative room topology for station interiors.

  Positions are shared Three.js X/Z coordinates. A pilot must enter through
  physically connected door openings; the client submits only movement axes.
  The ship stays docked until a separate server-authorized launch.
  """
  @walk_speed 14.0
  @human_walk_speed 3.6
  @turn_speed 1.8
  @entry_room "main_hangar"
  @pi :math.pi()
  @pitch_limit 89.0 * @pi / 180.0

  # Central aisle -> rear airlock -> concourse; side portals connect individual
  # service rooms. Keep these bounds aligned to the locally rendered geometry.
  # Rects are {room_id, min_x, max_x, min_z, max_z}. Earlier rectangles win
  # at overlaps, making the room label stable at every threshold.
  @rooms [
    {"main_hangar", -25.0, 25.0, -81.0, 60.0},
    {"airlock", -7.0, 7.0, -106.0, -81.0},
    {"concourse", -33.0, 33.0, -185.0, -105.0},
    {"repair_bay", -62.0, -34.0, -147.0, -113.0},
    {"trade_exchange", 34.0, 62.0, -147.0, -113.0},
    {"outfitting", -62.0, -34.0, -185.0, -151.0},
    {"resupply", 34.0, 62.0, -185.0, -151.0},
    {"mission_office", -27.0, -3.0, -214.0, -187.0},
    {"communications", 3.0, 27.0, -214.0, -187.0},
    # Short door apertures. All are overlapping with both adjacent floors.
    {"repair_bay", -36.0, -31.0, -134.0, -124.0},
    {"trade_exchange", 31.0, 36.0, -134.0, -124.0},
    {"outfitting", -36.0, -31.0, -175.0, -165.0},
    {"resupply", 31.0, 36.0, -175.0, -165.0},
    {"mission_office", -21.0, -11.0, -189.0, -181.0},
    {"communications", 11.0, 21.0, -189.0, -181.0}
  ]

  # Earth commissions the industrial archetype first. The arrival pose and
  # transit contact are unchanged; Mercury retains its tested quest layout.
  @refinery_rooms [
    {"main_hangar", -25.0, 25.0, -35.0, 60.0},
    {"industrial_spine", -8.0, 8.0, -101.0, -35.0},
    {"operations_control", -36.0, -10.0, -65.0, -40.0},
    {"cargo_control", 10.0, 36.0, -65.0, -40.0},
    {"processing_deck", -36.0, -10.0, -96.0, -71.0},
    {"transit_office", 10.0, 36.0, -96.0, -71.0},
    {"shuttle_bay", -22.0, 22.0, -126.0, -103.0},
    {"operations_control", -10.5, -7.5, -57.0, -47.0},
    {"cargo_control", 7.5, 10.5, -57.0, -47.0},
    {"processing_deck", -10.5, -7.5, -89.0, -79.0},
    {"transit_office", 7.5, 10.5, -89.0, -79.0},
    {"shuttle_bay", -6.0, 6.0, -104.0, -100.0}
  ]

  @doc "Station-owned layout selection; legacy layouts remain unchanged."
  def rooms("sol:surface:earth:arrival_site"), do: Core.World.EarthArrival.rooms()
  def rooms("sol:base:earth"), do: @refinery_rooms
  def rooms(_), do: @rooms

  @doc "Initial first-person position, shared by both interior archetypes."
  def initial, do: %{room_id: @entry_room, x: 0.0, z: 43.0, yaw: 0.0}

  @doc "The room label must agree with authoritative walkable geometry."
  def valid_pose?(pose, station_id \\ nil)

  def valid_pose?(%{room_id: name, x: x, z: z, yaw: yaw} = pose, station_id)
      when is_binary(name) and is_number(x) and is_number(z) and
             is_number(yaw) do
    finite?(x) and finite?(z) and finite?(yaw) and
      abs(yaw) <= 2 * @pi and valid_pitch?(Map.get(pose, :pitch, 0.0)) and
      room_at(x, z, station_id) == name and
      (station_id != "sol:surface:earth:arrival_site" or not Core.World.CompiledSurface.active?() or
         Core.World.CompiledSurface.valid?(Core.World.CompiledSurface.current(), x, z, Map.get(pose, :walk_y)))
  end

  def valid_pose?(_, _), do: false

  def from_saved(saved, station_id \\ nil)

  def from_saved(%{"room_id" => name, "x" => x, "z" => z, "yaw" => yaw} = saved, station_id) do
    pose = %{room_id: name, x: x, z: z, yaw: yaw}
    pose = if name == "earth_surface" and is_number(saved["walk_y"]), do: Map.put(pose, :walk_y, saved["walk_y"]), else: pose
    pose = if Map.has_key?(saved, "pitch"), do: Map.put(pose, :pitch, saved["pitch"]), else: pose
    if valid_pose?(pose, station_id), do: {:ok, pose}, else: :error
  end

  def from_saved(_, _), do: :error

  def dump(pose, station_id \\ nil) do
    if valid_pose?(pose, station_id) do
      saved = %{"room_id" => pose.room_id, "x" => pose.x, "z" => pose.z, "yaw" => pose.yaw}
      saved = if pose.room_id == "earth_surface" and is_number(Map.get(pose, :walk_y)), do: Map.put(saved, "walk_y", pose.walk_y), else: saved
      if Map.has_key?(pose, :pitch), do: Map.put(saved, "pitch", pose.pitch), else: saved
    end
  end

  @doc "Resolve a coordinate to one recognized station room or reject it."
  def room_at(x, z, station_id \\ nil)

  def room_at(x, z, station_id) when is_number(x) and is_number(z) do
    if finite?(x) and finite?(z) do
      Enum.find_value(rooms(station_id), fn {id, min_x, max_x, min_z, max_z} ->
        if x >= min_x and x <= max_x and z >= min_z and z <= max_z, do: id
      end)
    end
  end

  def room_at(_, _, _), do: nil

  def controls(%{"forward" => forward, "strafe" => strafe, "turn" => turn})
      when is_number(forward) and is_number(strafe) and is_number(turn) do
    if Enum.all?(
         [forward, strafe, turn],
         &(finite?(&1) and abs(&1) <= 1.0)
       ) do
      {:ok, %{forward: forward * 1.0, strafe: strafe * 1.0, turn: turn * 1.0}}
    else
      {:error, :invalid_station_controls}
    end
  end

  def controls(_), do: {:error, :invalid_station_controls}

  def idle, do: %{forward: 0.0, strafe: 0.0, turn: 0.0}

  def look(%{"delta_yaw" => yaw} = input) do
    pitch = Map.get(input, "delta_pitch", 0.0)

    if valid_look_delta?(yaw) and valid_look_delta?(pitch),
      do: {:ok, %{yaw: yaw * 1.0, pitch: pitch * 1.0}},
      else: {:error, :invalid_station_look}
  end

  def look(_), do: {:error, :invalid_station_look}

  def rotate(pose, %{yaw: yaw, pitch: pitch}) do
    pose = rotate(pose, yaw)
    # Keep legacy yaw-only poses compatible with saved room records.
    if pitch != 0.0 or Map.has_key?(pose, :pitch) do
      Map.put(
        pose,
        :pitch,
        max(
          -@pitch_limit,
          min(
            @pitch_limit,
            Map.get(pose, :pitch, 0.0) + pitch
          )
        )
      )
    else
      pose
    end
  end

  def rotate(pose, change) when is_number(change) do
    %{pose | yaw: wrap(pose.yaw + change)}
  end

  @doc """
  Move with swept substeps and axis sliding so even a long tick cannot cross
  an interior wall or enter a locked service area through its side.
  """
  def step(pose, input, elapsed, station_id \\ nil, door_gates \\ []) when is_number(elapsed) and elapsed > 0 do
    dt = min(elapsed, 0.2)
    yaw = wrap(pose.yaw + input.turn * @turn_speed * dt)

    magnitude =
      max(
        1.0,
        :math.sqrt(
          input.forward * input.forward +
            input.strafe * input.strafe
        )
      )

    speed = walk_speed(station_id)
    forward = input.forward / magnitude * speed * dt
    strafe = input.strafe / magnitude * speed * dt
    dx = :math.sin(yaw) * forward + :math.cos(yaw) * strafe
    dz = -:math.cos(yaw) * forward + :math.sin(yaw) * strafe

    if station_id == "sol:surface:earth:arrival_site" and Core.World.CompiledSurface.active?() and dx == 0.0 and dz == 0.0 do
      %{pose | yaw: yaw}
    else
      move(pose, dx, dz, yaw, station_id, door_gates)
    end
  end

  defp move(pose, dx, dz, yaw, station_id, door_gates) do
    # 0.35-unit swept subdivisions prevent jumping through thin walls and
    # preserve predictable collision when diagonal walking into corners.
    count = max(1, ceil(max(abs(dx), abs(dz)) / 0.35))

    {x, z} =
      Enum.reduce(1..count, {pose.x, pose.z}, fn _, {x, z} ->
        next_x = x + dx / count

        x =
          if next_x != x && room_at(next_x, z, station_id) && terrain_step?(station_id, x, z, next_x, z, door_gates),
            do: next_x,
            else: x

        next_z = z + dz / count

        z =
          if next_z != z && room_at(x, next_z, station_id) && terrain_step?(station_id, x, z, x, next_z, door_gates),
            do: next_z,
            else: z

        {x, z}
      end)

    %{pose | x: x, z: z, yaw: yaw, room_id: room_at(x, z, station_id) || pose.room_id}
  end

  defp walk_speed("sol:surface:earth:arrival_site") do
    if Core.World.CompiledSurface.active?() or Core.World.SurfaceStructureLayout.human_scale?(),
      do: @human_walk_speed,
      else: @walk_speed
  end

  defp walk_speed(_), do: @walk_speed

  defp terrain_step?("sol:surface:earth:arrival_site", x, z, next_x, next_z, gates) do
    if Core.World.CompiledSurface.active?() do
      Core.World.CompiledSurface.clear_step?(x, z, next_x, next_z)
    else
      Core.World.EarthTerrain.walkable_step?(x, z, next_x, next_z) and
        Core.World.SurfaceStructureLayout.clear_step?({x, z}, {next_x, next_z}) and
        Core.World.Ai3dDoors.clear_segment?(gates, {x, z}, {next_x, next_z})
    end
  end

  defp terrain_step?(_, _, _, _, _, _), do: true

  defp valid_look_delta?(n), do: is_number(n) and finite?(n) and abs(n) <= 0.35
  defp valid_pitch?(n), do: is_number(n) and finite?(n) and abs(n) <= @pitch_limit

  defp wrap(value), do: :math.atan2(:math.sin(value), :math.cos(value))
  defp finite?(value), do: value == value and abs(value) < 1.0e10
end
