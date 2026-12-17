defmodule Core.World.EarthArrival do
  @moduledoc """
  First passenger development region. Ground coordinates are local metres
  relative to SurfaceRegions' Earth anchor. The 16 km square is a temporary
  terrain-enabled walkable footprint, not the planet's extent. Keep orbital geometry
  and the ship berth separate from the passenger's playable location.
  """

  @station "sol:base:earth"
  @region "sol:surface:earth:arrival_site"

  alias Core.World.CompiledSurface

  def elevation(%{room_id: "earth_surface", x: x, z: z} = pose) do
    if CompiledSurface.active?() do
      case CompiledSurface.walking_ground(CompiledSurface.current(), x, z, Map.get(pose, :walk_y)) do
        {:ok, y} -> y
        _ -> nil
      end
    else
      Core.World.EarthTerrain.height(x, z)
    end
  end

  def elevation(_), do: nil

  def terrain_data_id do
    if CompiledSurface.active?(), do: CompiledSurface.id(), else: Core.World.EarthTerrain.data_id()
  end

  def recover(pose) do
    if CompiledSurface.active?() do
      case pose do
        %{room_id: "earth_surface", x: x, z: z} ->
          if CompiledSurface.valid?(CompiledSurface.current(), x, z, Map.get(pose, :walk_y)), do: pose, else: arrival()
        _ -> pose
      end
    else
      Core.World.SurfaceStructureLayout.recover(pose)
    end
  end

  def station_id, do: @station
  def region_id, do: @region

  def rooms do
    half = if CompiledSurface.active?(), do: CompiledSurface.half(), else: Core.World.EarthTerrain.coverage_half_m() * 1.0
    [{"earth_surface", -half, half, -half, half}]
  end

  def arrival, do: %{room_id: "earth_surface", x: 0.0, z: 8.0, yaw: 0.0}
  def orbital_return, do: %{room_id: "main_hangar", x: 10.0, z: 34.0, yaw: 0.0}

  def surface?(@station, %{room_id: "earth_surface"}), do: true
  def surface?(_, _), do: false

  def location(station, pose) do
    if surface?(station, pose), do: @region, else: station
  end

  def destination(@station, "transit", "board_surface"), do: {:ok, arrival()}
  def destination(@region, "return_shuttle", "return_orbit"), do: {:ok, orbital_return()}
  def destination(_, _, _), do: {:error, :surface_route_unavailable}
end
