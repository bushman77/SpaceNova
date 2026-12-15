defmodule SpaceNova.PilotLocation do
  @moduledoc """
  PostgreSQL boundary for authoritative pilot navigation and orbital pose.

  Voyage and pose updates touch separate columns to avoid erasing each other.
  No client coordinates are accepted. A saved pose only applies to the same
  physical ship, map, and voyage, never a subsequent visit to the same planet.

  A docked pose additionally records the canonical station identifier
  (`Core.Universe.Stations`), so a pilot reconnects to the station they
  actually moored at. Records written before station identity existed carry
  no identifier and are read as Green Starbase, which is the only station
  that could have written them.
  """
  alias Core.Universe.Navigation.Checkpoint, as: VoyageCheckpoint
  alias Core.Universe.{FreeFlightRegion, GreenStarbase, OrbitalEntry, Stations}

  alias Core.World.{
    ForwardBaseDocking,
    GreenStarbaseDocking,
    GreenStarbaseSafety,
    Movement,
    PlanetaryCollision,
    Position,
    StationSafety,
    StationInterior
  }

  alias SpaceNova.PilotLocation.Checkpoint
  alias SpaceNova.Repo

  @doc """
  Initialize a new pilot on Earth using the validated passenger checkpoint.
  The orbital berth is a temporary internal representation until physical
  grounded ship recovery exists. Never replace an established checkpoint.
  """
  def provision_earth_start(player_id, ship_id) do
    with {:ok, navigation} <- initial_earth_navigation(),
         {:ok, report} <- earth_start_report(ship_id),
         nil <- Repo.get_by(Checkpoint, player_id: player_id),
         :ok <- save_passenger_pose(player_id, "sol:earth", navigation, report) do
      {:ok, :earth_surface}
    else
      %Checkpoint{} -> {:error, :location_already_initialized}
      {:error, _} = error -> error
    end
  end

  @doc false
  def earth_start_report(ship_id) do
    with %{position: position} <- ForwardBaseDocking.launch_pose("earth"),
         %{position: berth, attitude: heading} <- ForwardBaseDocking.berth_pose(position, "earth"),
         pose <- Core.World.EarthArrival.arrival(),
         true <- StationInterior.valid_pose?(pose, Core.World.EarthArrival.region_id()) do
      {:ok, %{ship_instance_id: ship_id, position: berth, attitude: heading,
              docked: true, station_id: Core.World.EarthArrival.station_id(), station_position: pose}}
    else
      _ -> {:error, :earth_start_unavailable}
    end
  end

  defp initial_earth_navigation do
    with {:ok, position} <- Core.Universe.Sol.game_position_km("earth") do
      VoyageCheckpoint.load(%{
        "version" => 1, "status" => "idle", "location_id" => "earth",
        "origin_id" => "earth", "arrival_origin_id" => nil, "destination_id" => nil,
        "voyage_number" => 0, "free_flight" => false, "position_km" => position,
        "origin_position_km" => position, "destination_position_km" => nil,
        "cruise_speed_km_s" => 0.0, "travel_distance_km" => 0.0,
        "distance_travelled_km" => 0.0, "elapsed_ms" => 0, "duration_ms" => 0
      })
    end
  end

  def load_navigation(player_id) when is_integer(player_id) and player_id > 0 do
    case Repo.get_by(Checkpoint, player_id: player_id) do
      nil -> nil
      row -> row.navigation
    end
  end

  def save_navigation(player_id, data)
      when is_integer(player_id) and player_id > 0 and is_map(data) do
    with {:ok, _} <- VoyageCheckpoint.load(data) do
      now = DateTime.utc_now()
      # Once automated cruise replaces manual free flight, discard that
      # voyage's previous cockpit checkpoint. Returning to manual flight
      # later must never reuse old spatial coordinates.
      fields =
        if data["status"] == "traveling" and data["free_flight"] == false do
          [
            navigation: data,
            updated_at: now,
            pose_map_id: nil,
            pose_voyage_number: nil,
            pose_ship_instance_id: nil,
            pose_position: nil,
            pose_attitude: nil
          ]
        else
          [navigation: data, updated_at: now]
        end

      case Repo.insert(%Checkpoint{player_id: player_id, navigation: data},
             on_conflict: [set: fields],
             conflict_target: [:player_id]
           ) do
        {:ok, _} -> :ok
        {:error, error} -> {:error, error}
      end
    end
  end

  def save_pose(
        player_id,
        map_id,
        %{status: :idle, location_id: body_id, voyage_number: voyage_number} = navigation,
        %{ship_instance_id: ship_id, position: position, attitude: attitude} = report
      )
      when is_integer(player_id) and player_id > 0 and
             is_integer(ship_id) and ship_id > 0 and
             is_integer(voyage_number) and voyage_number >= 0 and is_binary(body_id) do
    if map_id == OrbitalEntry.map_id(body_id) and
         valid_pose?(player_id, map_id, position, attitude) do
      save_pose_row(
        player_id,
        map_id,
        navigation,
        voyage_number,
        ship_id,
        position,
        attitude,
        Map.get(report, :docked, false) == true,
        Map.get(report, :station_position),
        Map.get(report, :station_id)
      )
    else
      :ok
    end
  end

  # A suspended conventional cockpit in free space has a local pose too.
  # Its authoritative SOL position is stored independently in navigation.
  def save_pose(
        player_id,
        map_id,
        %{
          status: status,
          location_id: location_id,
          free_flight: free_flight,
          voyage_number: voyage_number,
          tactical_encounter: nil
        } = navigation,
        %{ship_instance_id: ship_id, position: position, attitude: attitude} = report
      )
      when is_integer(player_id) and player_id > 0 and
             is_integer(ship_id) and ship_id > 0 and
             is_integer(voyage_number) and voyage_number >= 0 and
             ((status == :traveling and free_flight == true) or
                (status == :idle and is_nil(location_id))) do
    if map_id == FreeFlightRegion.map_id(player_id) and
         valid_pose?(player_id, map_id, position, attitude) and
         not (GreenStarbase.nearby?(navigation) and GreenStarbaseSafety.inside?(position)) do
      save_pose_row(
        player_id,
        map_id,
        navigation,
        voyage_number,
        ship_id,
        position,
        attitude,
        Map.get(report, :docked, false) == true,
        Map.get(report, :station_position),
        Map.get(report, :station_id)
      )
    else
      :ok
    end
  end

  # In automated cruise there is no conventional ship pose to retain.
  # An ongoing tactical encounter must be settled first.
  def save_pose(_player_id, _map_id, _navigation, _report), do: :ok

  @doc "Strict checkpoint for a verified passenger transfer; never silently ignore it."
  def save_passenger_pose(
        player_id,
        "sol:earth",
        %{status: :idle, location_id: "earth", voyage_number: voyage} = navigation,
        %{
          ship_instance_id: ship_id,
          position: position,
          attitude: attitude,
          station_id: station,
          docked: true,
          station_position: pose
        }
      )
      when is_integer(player_id) and player_id > 0 and is_integer(ship_id) and ship_id > 0 and
             is_integer(voyage) and voyage >= 0 do
    with true <- station == Core.World.EarthArrival.station_id(),
         true <- valid_pose?(player_id, "sol:earth", position, attitude),
         ^station <- berth_station(player_id, "sol:earth", station, position),
         true <-
           StationInterior.valid_pose?(pose, Core.World.EarthArrival.location(station, pose)) do
      save_pose_row(
        player_id,
        "sol:earth",
        navigation,
        voyage,
        ship_id,
        position,
        attitude,
        true,
        pose,
        station
      )
    else
      _ -> {:error, :invalid_passenger_checkpoint}
    end
  end

  def save_passenger_pose(_, _, _, _), do: {:error, :invalid_passenger_checkpoint}

  defp save_pose_row(
         player_id,
         map_id,
         navigation,
         voyage_number,
         ship_id,
         position,
         attitude,
         docked?,
         station_position,
         station_id
       ) do
    now = DateTime.utc_now()
    location = xyz(position)
    berth = if docked?, do: berth_station(player_id, map_id, station_id, position)

    location =
      if berth do
        location = location |> Map.put("docked", true) |> Map.put("station_id", berth)

        if Core.World.EarthArrival.surface?(berth, station_position) do
          case StationInterior.dump(station_position, Core.World.EarthArrival.region_id()) do
            nil ->
              location

            room ->
              location
              |> Map.put("surface_region_id", Core.World.EarthArrival.region_id())
              |> Map.put("surface_revision", 1)
              |> Map.put("surface_room", room)
          end
        else
          case StationInterior.dump(station_position, berth) do
            nil -> location
            room -> Map.put(location, "station_room", room)
          end
        end
      else
        location
      end

    heading = angles(attitude)

    fields = [
      pose_map_id: map_id,
      pose_voyage_number: voyage_number,
      pose_ship_instance_id: ship_id,
      pose_position: location,
      pose_attitude: heading,
      updated_at: now
    ]

    record = %Checkpoint{
      player_id: player_id,
      navigation: VoyageCheckpoint.dump(navigation),
      pose_map_id: map_id,
      pose_voyage_number: voyage_number,
      pose_ship_instance_id: ship_id,
      pose_position: location,
      pose_attitude: heading
    }

    case Repo.insert(record,
           on_conflict: [set: fields],
           conflict_target: [:player_id]
         ) do
      {:ok, _} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  def restore_entry(player_id, ship_id, %{map_id: "sol:" <> _} = entry, voyage_number)
      when is_integer(player_id) and player_id > 0 and
             is_integer(ship_id) and ship_id > 0 and is_integer(voyage_number) do
    case Repo.get_by(Checkpoint, player_id: player_id) do
      %Checkpoint{
        pose_map_id: map_id,
        pose_voyage_number: ^voyage_number,
        pose_ship_instance_id: ^ship_id,
        pose_position: position_data,
        pose_attitude: attitude
      }
      when map_id == entry.map_id ->
        case parse_pose(position_data, attitude) do
          {:ok, position, attitude} ->
            if valid_pose?(player_id, map_id, position, attitude) and
                 not (Map.get(entry, :green_starbase_approach, false) and
                        GreenStarbaseSafety.inside?(position)) do
              updated = %{entry | position: position, attitude: attitude}

              berth =
                if Map.get(position_data, "docked") == true do
                  berth_station(player_id, map_id, Map.get(position_data, "station_id"), position)
                end

              if berth do
                docked =
                  updated |> Map.put(:docked, true) |> Map.put(:station_id, berth)

                saved_room =
                  if berth == Core.World.EarthArrival.station_id() and
                       position_data["surface_region_id"] == Core.World.EarthArrival.region_id() and
                       position_data["surface_revision"] == 1 do
                    StationInterior.from_saved(
                      Map.get(position_data, "surface_room"),
                      Core.World.EarthArrival.region_id()
                    )
                  else
                    StationInterior.from_saved(Map.get(position_data, "station_room"), berth)
                  end

                case saved_room do
                  {:ok, room} -> Map.put(docked, :station_position, room)
                  :error -> docked
                end
              else
                updated
              end
            else
              entry
            end

          :error ->
            entry
        end

      _ ->
        entry
    end
  end

  def restore_entry(_player_id, _ship_id, entry, _voyage), do: entry

  # A berth is only written, and only read back, where the server's own
  # station geometry still agrees with the pose in the matching map. A stale,
  # relocated or tampered record therefore restores as ordinary free flight
  # rather than as a dock at the wrong station.
  defp berth_station(player_id, map_id, station_id, position) do
    if station_id in [nil, GreenStarbase.id()] do
      if map_id == FreeFlightRegion.map_id(player_id) and
           GreenStarbaseDocking.inside_bay?(position),
         do: GreenStarbase.id()
    else
      case Stations.dockable_body(station_id) do
        {:ok, body_id} ->
          if map_id == OrbitalEntry.map_id(body_id) and
               ForwardBaseDocking.inside_berth_envelope?(position, body_id),
             do: station_id

        :error ->
          nil
      end
    end
  end

  defp valid_pose?(player_id, map_id, %Position{} = position, attitude) do
    if map_id == FreeFlightRegion.map_id(player_id) do
      # The private SOL cockpit has no planetary collision sphere. Validate
      # its exact server-owned XYZ bounds including altitude.
      match?(
        {:ok, _},
        Movement.destination(FreeFlightRegion.definition(player_id), position)
      ) and
        valid_angles?(attitude)
    else
      case Enum.find(OrbitalEntry.planet_maps(), &(&1.id == map_id)) do
        %{planet: planet} = map ->
          match?({:ok, _}, Movement.destination(map, position)) and
            valid_angles?(attitude) and
            PlanetaryCollision.first_contact(
              position,
              position,
              planet.center,
              planet.exclusion_radius
            ) == :clear and
            not inside_station?(position, map)

        _ ->
          false
      end
    end
  end

  defp valid_pose?(_, _, _, _), do: false

  defp inside_station?(position, map) do
    case StationSafety.warning(position, map) do
      %{clearance_km: clearance} when clearance <= 0 -> true
      _ -> false
    end
  end

  defp valid_angles?(%{yaw: yaw, pitch: pitch, roll: roll}) do
    Enum.all?([yaw, pitch, roll], fn a -> finite?(a) and abs(a) < 10 end)
  end

  defp valid_angles?(_), do: false
  defp finite?(n) when is_number(n), do: n == n and abs(n) < 1.0e12
  defp finite?(_), do: false

  defp xyz(%Position{x: x, y: y, z: z}), do: %{"x" => x, "y" => y, "z" => z}

  defp angles(%{yaw: yaw, pitch: pitch, roll: roll}),
    do: %{"yaw" => yaw, "pitch" => pitch, "roll" => roll}

  defp parse_pose(
         %{"x" => x, "y" => y, "z" => z},
         %{"yaw" => yaw, "pitch" => pitch, "roll" => roll}
       ) do
    if Enum.all?([x, y, z, yaw, pitch, roll], &finite?/1) do
      {:ok, %Position{x: x, y: y, z: z}, %{yaw: yaw, pitch: pitch, roll: roll}}
    else
      :error
    end
  end

  defp parse_pose(_, _), do: :error
end
