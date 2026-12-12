defmodule Core.Universe.SurfaceTransit do
  @moduledoc """
  Initial SOL passenger-route catalog. A physical surface, a dockable
  orbital station and a commissioned route are independent capabilities.
  Earth has a development-only, immediate shuttle route; full passenger
  transit simulation and production commissioning remain separate. This module never moves a pilot or ship.
  """

  alias Core.Universe.{Sol, Stations, SurfaceRegions}

  @solid_bodies ~w(mercury venus earth mars pluto)
  @earth_route %{
    id: "sol.earth.surface_taxi",
    revision: 1,
    body_id: "earth",
    station_id: "sol:base:earth",
    destination_id: "sol:surface:earth:arrival_site",
    status: :development
  }

  @doc "Whether a registered SOL body has a solid surface, not landing permission."
  def surface_capable?(body_id),
    do: Sol.destination?(body_id) and body_id in @solid_bodies

  @doc "Read the planned route from its canonical orbital station."
  def route_from(station_id) do
    with {:ok, body_id} <- Stations.dockable_body(station_id),
         true <- surface_capable?(body_id),
         true <- station_id == @earth_route.station_id,
         {:ok, %{body_id: ^body_id}} <- SurfaceRegions.fetch(@earth_route.destination_id) do
      {:ok, @earth_route}
    else
      _ -> {:error, :surface_route_unavailable}
    end
  end

  @doc "Resolve the registered development route only when its endpoint is ready."
  def boarding_route(station_id) do
    with {:ok, route} <- route_from(station_id),
         {:ok, %{status: :development_ready}} <- SurfaceRegions.fetch(route.destination_id),
         :ok <- Core.World.ZoneAccess.gateway_entry() do
      {:ok, route}
    else
      {:error, _} = error -> error
      _ -> {:error, :surface_service_uncommissioned}
    end
  end
end
