defmodule SpaceNova.Quest.Router do
  @moduledoc """
  Immutable index of validated personal mission event bindings. Only targeted
  station events are supported here; future global subscriptions require their
  own reviewed matching and ownership contracts.
  """

  require Logger
  alias SpaceNova.Quest.{Campaign, Event, State}

  def new(missions, npc_registry) when is_list(missions) do
    Enum.reduce_while(missions, {:ok, %{}, MapSet.new()}, fn mission, {:ok, index, ids} ->
      with :ok <- Campaign.validate(mission, npc_registry),
           false <- MapSet.member?(ids, {mission.id, mission.revision}) do
        next =
          Enum.reduce(bindings(mission), index, fn {kind, contact}, acc ->
            Map.put(acc, {mission.id, mission.revision, kind, contact}, mission)
          end)

        {:cont, {:ok, next, MapSet.put(ids, {mission.id, mission.revision})}}
      else
        true -> {:halt, {:error, :duplicate_mission_revision}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, index, _ids} ->
        with :ok <- Campaign.validate_sequence(missions), do: {:ok, index}

      error ->
        error
    end
  end

  def route(index, %Event{} = event, states) when is_map(index) and is_map(states) do
    key = {event.mission_id, event.revision, event.kind, event.contact}

    with {true, :invalid_event} <- {Event.valid?(event), :invalid_event},
         {{:ok, mission}, :index_miss} <- {Map.fetch(index, key), :index_miss},
         {{:ok, %State{status: status} = state}, :state_miss}
         when status in [:available, :active] <-
           {Map.fetch(states, {event.pilot_id, event.mission_id}), :state_miss},
         {true, :state_mismatch} <- {State.matches?(state, event), :state_mismatch} do
      {:ok, mission, state}
    else
      {_, reason} -> ignore(reason, event)
    end
  end

  def route(_, event, _), do: ignore(:invalid_route_input, event)

  defp ignore(reason, event) do
    if SpaceNova.Quest.Station.enabled?() do
      metadata =
        if is_struct(event, Event),
          do: [pilot_id: event.pilot_id, mission_id: event.mission_id, event_kind: event.kind],
          else: []

      Logger.debug("Quest route ignored: #{reason}", [quest_reason: reason] ++ metadata)
    end

    :ignored
  end

  defp bindings(mission) do
    [{:accept, mission.accept}, {:turn_in, mission.turn_in}] ++
      Enum.flat_map(mission.objectives, fn
        %{event: "dialogue", contact: contact} -> [{:dialogue, contact}]
        %{event: "fee_confirmed", contact: contact} -> [{:fee_confirmed, contact}]
        %{event: "combat_resolved", combat: binding} ->
          [{:combat_armed, binding}, {:combat_failed, binding}, {:combat_resolved, binding}]
        %{event: "settlement"} -> []
      end)
  end
end
