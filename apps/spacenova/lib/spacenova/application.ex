defmodule SpaceNova.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    with :ok <- configure_compiled_surface() do
      start_world()
    end
  end

  defp configure_compiled_surface do
    Core.World.CompiledSurface.clear()
    case Application.get_env(:spacenova, :compiled_surface_root) do
      nil -> :ok
      root ->
        with {:ok, zone} <- SpaceNova.World.CompiledZone.load(root, "sol", "earth", "continental_gateway", "0001"),
             :ok <- Core.World.CompiledSurface.commission(zone) do
          Logger.info("SpaceNova compiled surface commissioned: #{Core.World.CompiledSurface.id()} (verified revision)")
          :ok
        end
    end
  end

  defp start_world do
    world_options = Application.get_env(:core, Core.World, [])

    # The Core physics simulator stays independent of PostgreSQL; the
    # actual game supervisor supplies server-only persistence callbacks.
    world_options =
      if Application.get_env(:spacenova, :persist_pilot_locations, true) do
        Keyword.merge(world_options,
          voyage_loader: &SpaceNova.PilotLocation.load_navigation/1,
          voyage_saver: &SpaceNova.PilotLocation.save_navigation/2
        )
      else
        world_options
      end

    children = [
      SpaceNova.Repo,
      SpaceNova.Quest.Catalog,
      {DNSCluster, query: Application.get_env(:spacenova, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: SpaceNova.PubSub},
      %{
        id: Core.World.Supervisor,
        start: {SpaceNova.World.EquipmentRestoration, :start_world, [world_options]},
        type: :supervisor,
        shutdown: :infinity
      }
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: SpaceNova.Supervisor)
  end
end
