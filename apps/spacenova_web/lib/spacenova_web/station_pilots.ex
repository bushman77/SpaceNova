defmodule SpaceNovaWeb.StationPilots do
  @moduledoc """
  Shared station interior presentation, scoped by canonical station identity.

  Presence follows the station a pilot is actually moored at, never the map
  they are flying in. Pilots berthed at the same station see each other even
  though the Green Starbase exists separately inside each pilot's private
  deep-space region, and pilots berthed at different stations never appear
  in each other's interiors.

  Queries only active sessions and MapServer-verified parked poses; no
  private combat state and no client-supplied identity, station or position
  is accepted.
  """
  alias Core.World.{MapServer, SessionManager}
  alias SpaceNova.Accounts

  def snapshot(id, session_id, names \\ %{}) do
    with {:ok, %{player_id: ^id} = own} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, %{station_id: station_id}} when is_binary(station_id) <- pose(own) do
      rows =
        SessionManager.active_sessions(SessionManager)
        |> Enum.filter(fn session ->
          is_integer(session.player_id) and session.player_id != id
        end)
        |> Enum.flat_map(fn session ->
          case pose(session) do
            {:ok, %{station_id: ^station_id} = position} ->
              [position |> Map.delete(:station_id) |> Map.put(:player_id, session.player_id)]

            _ ->
              []
          end
        end)
        |> Enum.sort_by(& &1.player_id)

      ids = Enum.map(rows, & &1.player_id)
      names = Map.take(names, ids)
      missing = Enum.reject(ids, &Map.has_key?(names, &1))

      names =
        if missing == [],
          do: names,
          else:
            Map.merge(
              names,
              Map.new(Accounts.get_player_accounts(missing), &{&1.id, &1.pilot_name})
            )

      avatars =
        for row <- rows,
            name = Map.get(names, row.player_id),
            is_binary(name),
            do: Map.put(row, :pilot_name, name)

      {:ok, avatars, names}
    else
      _ -> {:error, "not_docked"}
    end
  end

  # MapServer only answers for a live, parked ship that owns the session, and
  # it reports the berth's own station, so neither the station nor the pose
  # can be spoofed by a caller.
  defp pose(%{map_id: map_id, player_id: id, id: session_id, entity_id: entity_id})
       when is_integer(id) and is_binary(map_id) do
    # A private map can terminate between session enumeration and the read.
    try do
      MapServer.station_pose(Core.World.Registry, map_id, session_id, entity_id)
    catch
      :exit, _ -> {:error, :map_unavailable}
    end
  end

  defp pose(_), do: {:error, :not_docked}
end
