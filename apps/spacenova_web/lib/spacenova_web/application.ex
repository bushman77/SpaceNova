defmodule SpaceNovaWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      SpaceNovaWeb.Telemetry,
      SpaceNovaWeb.HelmetManager,
      SpaceNovaWeb.NativeLoginLimiter,
      SpaceNovaWeb.ChatLimiter,
      SpaceNovaWeb.PilotPresence,
      SpaceNovaWeb.PartyManager,
      {SpaceNovaWeb.TerrainStore,
       directory: Application.get_env(:spacenova_web, :terrain_pack_directory)},
      # Start a worker by calling: SpaceNovaWeb.Worker.start_link(arg)
      # {SpaceNovaWeb.Worker, arg},
      # Start to serve requests, typically the last entry
      SpaceNovaWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: SpaceNovaWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SpaceNovaWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
