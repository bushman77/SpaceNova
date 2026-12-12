defmodule Core.World.ZoneAccessIntegrationTest do
  use ExUnit.Case, async: false
  alias Core.Universe.SurfaceTransit
  alias Core.World.{EarthArrival, EarthTerrain}

  setup do
    previous = Application.fetch_env(:core, :enforce_published_zones)
    Application.put_env(:core, :enforce_published_zones, true)
    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:core, :enforce_published_zones, value)
        :error -> Application.delete_env(:core, :enforce_published_zones)
      end
    end)
    :ok
  end

  test "strict staging gate blocks the uncompiled Gateway without blocking its exit" do
    assert {:ok, _} = SurfaceTransit.route_from("sol:base:earth")
    assert {:error, :zone_unavailable} = SurfaceTransit.boarding_route("sol:base:earth")
    assert {:error, :zone_unavailable} = EarthArrival.destination("sol:base:earth", "transit", "board_surface")
    refute EarthTerrain.walkable_step?(0, 8, 1, 8)
    assert {:ok, %{room_id: "main_hangar"}} =
      EarthArrival.destination("sol:surface:earth:arrival_site", "return_shuttle", "return_orbit")
  end
end
