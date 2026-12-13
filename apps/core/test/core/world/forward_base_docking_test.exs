defmodule Core.World.ForwardBaseDockingTest do
  use ExUnit.Case, async: true

  alias Core.Universe.{OrbitalEntry, Sol}
  alias Core.World.{Entity, ForwardBaseDocking, PlanetaryCollision, Position}

  @body "mercury"

  defp station, do: OrbitalEntry.space_base(@body)

  # A position at `clearance` km outside the hull, on the station's +X face
  # unless another bearing is given.
  defp at(clearance, bearing \\ {1.0, 0.0}) do
    %{position_3d: center, collision_radius_km: radius} = station()
    {bx, by} = bearing
    distance = radius + clearance
    %Position{x: center.x + bx * distance, y: center.y + by * distance, z: center.z}
  end

  defp ship(position, overrides \\ []) do
    struct!(
      %Entity{
        id: 1,
        kind: :player,
        player_id: 1,
        session_id: 1,
        position: position,
        speed: 120.0,
        hull: 100,
        max_hull: 100,
        shields: 50,
        max_shields: 50,
        shield_absorption: 0.5,
        damage: 10,
        attack_range: 400.0,
        attack_cooldown_ticks: 5,
        next_attack_tick: 0,
        status: :alive
      },
      overrides
    )
  end

  test "the berth envelope is a thin shell outside the protected hull" do
    %{collision_radius_km: radius} = station()
    assert ForwardBaseDocking.inside_berth_envelope?(at(0.0), @body)
    assert ForwardBaseDocking.inside_berth_envelope?(at(20.0), @body)
    assert ForwardBaseDocking.inside_berth_envelope?(at(120.0), @body)
    refute ForwardBaseDocking.inside_berth_envelope?(at(120.1), @body)
    refute ForwardBaseDocking.inside_berth_envelope?(at(1_000.0), @body)
    # Inside the hull is never a berth: that is a collision, resolved by
    # StationSafety before docking is ever considered.
    refute ForwardBaseDocking.inside_berth_envelope?(at(-1.0), @body)
    assert ForwardBaseDocking.hull_clearance_km(at(5.0), @body) == 5.0
    assert radius == 600.0
  end

  test "the envelope reaches the station on every bearing, not one face" do
    for bearing <- [{1.0, 0.0}, {-1.0, 0.0}, {0.0, 1.0}, {0.0, -1.0}, {0.7071, 0.7071}] do
      assert ForwardBaseDocking.inside_berth_envelope?(at(10.0, bearing), @body)
    end
  end

  test "an unregistered body has no berth, no poses and no clearance" do
    refute ForwardBaseDocking.inside_berth_envelope?(at(10.0), "ceres")
    assert ForwardBaseDocking.station("ceres") == nil
    assert ForwardBaseDocking.launch_pose("ceres") == nil
    assert ForwardBaseDocking.berth_pose(at(10.0), "ceres") == nil
    assert ForwardBaseDocking.hull_clearance_km(at(10.0), "ceres") == nil
  end

  test "a stationary ship in the envelope is ready for both docking paths" do
    ready = ship(at(10.0))
    assert ForwardBaseDocking.ready?(ready, @body) == :ok
    assert ForwardBaseDocking.auto_ready?(ready, @body) == :ok
  end

  test "docking is refused outside the boundary, in flight, or in combat" do
    assert ForwardBaseDocking.ready?(ship(at(400.0)), @body) ==
             {:error, :outside_docking_boundary}

    assert ForwardBaseDocking.ready?(ship(at(10.0), destination: at(20.0)), @body) ==
             {:error, :stop_navigation_first}

    assert ForwardBaseDocking.ready?(
             ship(at(10.0), route_waypoints: [at(20.0)]),
             @body
           ) ==
             {:error, :stop_navigation_first}

    assert ForwardBaseDocking.ready?(
             ship(at(10.0), navigation_mode: :autopilot),
             @body
           ) ==
             {:error, :stop_navigation_first}

    assert ForwardBaseDocking.ready?(ship(at(10.0), throttle: 0.4), @body) ==
             {:error, :reduce_speed_to_dock}

    assert ForwardBaseDocking.ready?(ship(at(10.0), cruise_speed: 40.0), @body) ==
             {:error, :reduce_speed_to_dock}

    assert ForwardBaseDocking.ready?(
             ship(at(10.0), velocity: %{x: 30.0, y: 0.0, z: 0.0}),
             @body
           ) ==
             {:error, :reduce_speed_to_dock}

    assert ForwardBaseDocking.ready?(
             ship(at(10.0), engaged_target_id: 7),
             @body
           ) ==
             {:error, :disengage_combat_first}

    assert ForwardBaseDocking.ready?(ship(at(10.0), status: :destroyed), @body) ==
             {:error, :ship_destroyed}
  end

  test "the automatic sequence demands a stop where the manual request tolerates drift" do
    drifting = ship(at(10.0), cruise_speed: 6.0)
    assert ForwardBaseDocking.ready?(drifting, @body) == :ok
    assert ForwardBaseDocking.auto_ready?(drifting, @body) == {:error, :ship_still_moving}

    coasting = ship(at(10.0), velocity: %{x: 0.0, y: 4.0, z: 0.0})
    assert ForwardBaseDocking.ready?(coasting, @body) == :ok
    assert ForwardBaseDocking.auto_ready?(coasting, @body) == {:error, :ship_still_moving}

    assert ForwardBaseDocking.auto_ready?(
             ship(at(10.0), cruise_speed: 0.4),
             @body
           ) == :ok
  end

  test "a corrupt velocity vector can never satisfy a speed check" do
    assert ForwardBaseDocking.ready?(ship(at(10.0), velocity: %{}), @body) ==
             {:error, :reduce_speed_to_dock}
  end

  test "parking keeps the arrival bearing and clears the hull by a real margin" do
    %{position_3d: center, collision_radius_km: radius} = station()
    arrived = at(0.1, {0.0, -1.0})
    parked = ForwardBaseDocking.park(ship(arrived, cruise_speed: 0.2), @body)

    assert parked.docked
    assert_in_delta parked.position.x, center.x, 1.0e-6
    assert_in_delta parked.position.y, center.y - (radius + 20.0), 1.0e-6
    assert_in_delta ForwardBaseDocking.hull_clearance_km(parked.position, @body), 20.0, 1.0e-6
    assert ForwardBaseDocking.inside_berth_envelope?(parked.position, @body)
    # Parked nose-in: facing the station it is moored to, which is +Y here.
    assert_in_delta :math.sin(parked.attitude.yaw), 0.0, 1.0e-9
    assert_in_delta -:math.cos(parked.attitude.yaw), 1.0, 1.0e-9
  end

  test "parking stops the ship and drops navigation, targets and momentum" do
    parked =
      ForwardBaseDocking.park(
        ship(at(5.0),
          destination: at(50.0),
          route_waypoints: [at(60.0)],
          navigation_mode: :autopilot,
          target_id: 3,
          engaged_target_id: 4,
          throttle: 1.0,
          cruise_speed: 90.0,
          velocity: %{x: 10.0, y: -4.0, z: 2.0},
          drift_velocity: %{x: 3.0, y: 1.0, z: 0.0},
          angular_velocity: %{yaw: 0.4, pitch: 0.1, roll: 0.0},
          rotation_input: %{yaw: 1.0, pitch: 0.0, roll: 0.0}
        ),
        @body
      )

    assert parked.docked
    assert parked.destination == nil
    assert parked.route_waypoints == []
    assert parked.navigation_mode == :manual
    assert parked.target_id == nil
    assert parked.engaged_target_id == nil
    assert parked.throttle == 0.0
    assert parked.cruise_speed == 0.0
    assert parked.velocity == %{x: 0.0, y: 0.0, z: 0.0}
    assert parked.drift_velocity == %{x: 0.0, y: 0.0, z: 0.0}
    assert parked.angular_velocity == %{yaw: 0.0, pitch: 0.0, roll: 0.0}
    assert parked.rotation_input == %{yaw: 0.0, pitch: 0.0, roll: 0.0}
    assert parked.orientation != nil
  end

  test "parking twice is idempotent, so a restored berth does not drift" do
    once = ForwardBaseDocking.park(ship(at(3.0, {0.3, 0.9539})), @body)
    twice = ForwardBaseDocking.park(once, @body)
    assert_in_delta once.position.x, twice.position.x, 1.0e-9
    assert_in_delta once.position.y, twice.position.y, 1.0e-9
    assert_in_delta once.position.z, twice.position.z, 1.0e-9
    assert_in_delta once.attitude.yaw, twice.attitude.yaw, 1.0e-12
  end

  test "a degenerate pose on the station axis still berths deterministically" do
    %{position_3d: center} = station()
    parked = ForwardBaseDocking.park(ship(struct!(Position, center)), @body)
    assert ForwardBaseDocking.inside_berth_envelope?(parked.position, @body)
  end

  test "the launch pose clears the hull, the berth envelope and the planet" do
    %{position_3d: center, collision_radius_km: radius} = station()
    planet = OrbitalEntry.center(@body)
    {:ok, planet_radius} = Sol.planet_radius_km(@body)
    %{position: position, attitude: attitude} = ForwardBaseDocking.launch_pose(@body)

    clearance = ForwardBaseDocking.hull_clearance_km(position, @body)
    assert_in_delta clearance, 800.0, 1.0e-6
    # Outside the envelope, so a launch cannot immediately re-arm the hold.
    refute ForwardBaseDocking.inside_berth_envelope?(position, @body)

    # Radially outward from the planet through the station, so it is clear of
    # the lethal exclusion sphere and not merely of the station.
    assert position.x > center.x
    map = Enum.find(OrbitalEntry.planet_maps(), &(&1.id == OrbitalEntry.map_id(@body)))

    assert PlanetaryCollision.first_contact(
             position,
             position,
             planet,
             map.planet.exclusion_radius
           ) == :clear

    planet_distance =
      :math.sqrt(
        :math.pow(position.x - planet.x, 2) +
          :math.pow(position.y - planet.y, 2) + :math.pow(position.z - planet.z, 2)
      )

    assert planet_distance > planet_radius * 1.08
    assert position.x < map.width and position.y < map.height
    assert position.z >= map.altitude_min and position.z <= map.altitude_max

    # Facing away from the station: heading zero is -Y, so the forward
    # vector is (sin yaw, -cos yaw) and must point along +X here.
    assert_in_delta :math.sin(attitude.yaw), 1.0, 1.0e-9
    assert_in_delta -:math.cos(attitude.yaw), 0.0, 1.0e-9
    assert attitude.pitch == 0.0 and attitude.roll == 0.0
    assert radius == 600.0
  end

  # SpaceNova.PilotLocation refuses to save or restore any planetary pose that
  # StationSafety reports as inside a station hull (clearance <= 0). A berth
  # resting exactly on the collision boundary would therefore be dropped on
  # logout, so the berth radius has to leave real clearance. That module
  # cannot be exercised from this app, so the invariant is pinned here.
  test "a berth and a launch pose both survive the persistence clearance check" do
    map = Enum.find(OrbitalEntry.planet_maps(), &(&1.id == OrbitalEntry.map_id(@body)))

    for {label, position} <- [
          {"berth", ForwardBaseDocking.park(ship(at(0.0)), @body).position},
          {"launch", ForwardBaseDocking.launch_pose(@body).position}
        ] do
      assert %{clearance_km: clearance} = Core.World.StationSafety.warning(position, map)
      assert clearance > 0.0, "#{label} pose would be rejected as inside the hull"
    end

    # A ship resting on the raw collision boundary is what the old pose would
    # have been, and it is exactly the case the berth radius exists to avoid.
    assert %{clearance_km: +0.0} =
             Core.World.StationSafety.warning(at(0.0), map)
  end

  test "every registered planet's berth clears the persistence check too" do
    for %{id: body_id} <- Sol.planets() do
      map =
        Enum.find(
          OrbitalEntry.planet_maps(),
          &(&1.id == OrbitalEntry.map_id(body_id))
        )

      %{position_3d: center, collision_radius_km: radius} = OrbitalEntry.space_base(body_id)
      arrival = %Position{x: center.x + radius, y: center.y, z: center.z}
      berth = ForwardBaseDocking.berth_pose(arrival, body_id).position

      assert %{clearance_km: clearance} = Core.World.StationSafety.warning(berth, map)
      assert clearance > 0.0, "#{body_id} berth would be rejected as inside the hull"
    end
  end

  test "every registered planet has a launch pose clear of its own exclusion sphere" do
    for %{id: body_id} <- Sol.planets() do
      %{position: position} = ForwardBaseDocking.launch_pose(body_id)
      planet = OrbitalEntry.center(body_id)

      map =
        Enum.find(
          OrbitalEntry.planet_maps(),
          &(&1.id == OrbitalEntry.map_id(body_id))
        )

      assert PlanetaryCollision.first_contact(
               position,
               position,
               planet,
               map.planet.exclusion_radius
             ) == :clear,
             "#{body_id} launch pose is inside its exclusion sphere"

      refute ForwardBaseDocking.inside_berth_envelope?(position, body_id),
             "#{body_id} launch pose would immediately re-dock"
    end
  end
end
