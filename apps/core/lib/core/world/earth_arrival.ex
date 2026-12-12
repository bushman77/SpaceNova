defmodule Core.World.EarthArrival do
  @moduledoc """
  First passenger development region. Ground coordinates are local metres
  relative to SurfaceRegions' Earth anchor. The 16 km square is a temporary
  terrain-enabled walkable footprint, not the planet's extent. Keep orbital geometry
  and the ship berth separate from the passenger's playable location.
  """

  @station "sol:base:earth"
  @region "sol:surface:earth:arrival_site"

  def elevation(%{room_id: "earth_surface", x: x, z: z}),
    do: Core.World.EarthTerrain.height(x, z)

  def elevation(_), do: nil

  def station_id, do: @station
  def region_id, do: @region

  def rooms do
    half = Core.World.EarthTerrain.coverage_half_m() * 1.0
    [{"earth_surface", -half, half, -half, half}]
  end

  def arrival, do: %{room_id: "earth_surface", x: 0.0, z: 8.0, yaw: 0.0}
  def orbital_return, do: %{room_id: "main_hangar", x: 10.0, z: 34.0, yaw: 0.0}

  def surface?(@station, %{room_id: "earth_surface"}), do: true
  def surface?(_, _), do: false

  def location(station, pose) do
    if surface?(station, pose), do: @region, else: station
  end

  def destination(@station, "transit", "board_surface") do
    with :ok <- Core.World.ZoneAccess.gateway_entry(), do: {:ok, arrival()}
  end
  def destination(@region, "return_shuttle", "return_orbit"), do: {:ok, orbital_return()}
  def destination(_, _, _), do: {:error, :surface_route_unavailable}
end
