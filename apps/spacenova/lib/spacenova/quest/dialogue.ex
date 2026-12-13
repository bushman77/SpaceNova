defmodule SpaceNova.Quest.Dialogue do
  @moduledoc """
  Pure projection of eligible campaign conversation actions. Accepts a
  server-validated station reply and server-owned state/facts, never a
  client-supplied location. The caller must maintain a session-bound,
  single-use offer or fee-preview context and revalidate before settlement.
  A projected option is not an authorized event or a committed effect.
  """

  require Logger
  alias SpaceNova.Quest.{Engine, Registry, State}

  def options(mission, state, registry, reply, facts, previous \\ nil)

  def options(
        %{id: id, revision: revision} = mission,
        %State{mission_id: id, revision: revision, owner: {:player, pilot_id}} = state,
        registry,
        %{station_id: station, attendant_id: npc, name: name},
        %{pilot_id: pilot_id} = facts,
        previous
      )
      when is_binary(station) and is_binary(npc) do
    with {true, :scope_mismatch} <- {in_scope?(state.scope, station), :scope_mismatch},
         {{:ok, %{name: ^name}}, :roster_mismatch} <-
           {Registry.fetch(registry, station, npc), :roster_mismatch} do
      mission
      |> bindings(state, facts, previous)
      |> Enum.flat_map(fn
        {kind, %{station: ^station, npc: ^npc, topic: topic}} ->
          case Registry.topic(registry, station, npc, topic) do
            {:ok, definition} ->
              label =
                if kind == :review_fee, do: "Review completed record", else: definition.label

              [%{id: topic, label: label, kind: kind}]

            :error ->
              debug(:missing_authored_topic, mission, facts)
              []
          end

        _ ->
          []
      end)
    else
      {_, reason} ->
        debug(reason, mission, facts)
        []
    end
  end

  def options(mission, _, _, _, facts, _) do
    debug(:invalid_projection_identity, mission, facts)
    []
  end

  @doc "Resolve a visible choice to its authored response. Mutation responses must wait for commit."
  def resolve(mission, state, registry, reply, facts, previous, topic) do
    with %{} = option <-
           Enum.find(options(mission, state, registry, reply, facts, previous), &(&1.id == topic)),
         {:ok, definition} <-
           Registry.topic(registry, reply.station_id, reply.attendant_id, topic) do
      {:ok, Map.put(option, :response, definition.response)}
    else
      _ ->
        debug(:invalid_station_topic, mission, facts)
        {:error, :invalid_station_topic}
    end
  end

  defp debug(reason, mission, facts) do
    if SpaceNova.Quest.Station.enabled?() do
      pilot_id = if is_map(facts), do: Map.get(facts, :pilot_id)
      mission_id = if is_map(mission), do: Map.get(mission, :id)

      Logger.debug("Quest dialogue declined: #{reason}",
        quest_reason: reason,
        pilot_id: pilot_id,
        mission_id: mission_id,
        event_kind: :dialogue
      )
    end
  end

  defp bindings(mission, %State{status: :available}, facts, previous) do
    if Engine.eligible?(mission.prerequisite, Map.get(facts, :prerequisite)) do
      case previous do
        {:offer, contact} when contact == mission.offer -> [{:accept, mission.accept}]
        _ -> [{:offer, mission.offer}]
      end
    else
      debug(:unmet_prerequisite, mission, facts)
      []
    end
  end

  defp bindings(mission, %State{status: status} = state, _facts, previous)
       when status in [:active, :completed] do
    objectives = Enum.flat_map(mission.objectives, &objective_bindings(&1, state, previous))

    if status == :active and Engine.ready_to_settle?(mission, state) do
      objectives ++ [{:turn_in, mission.turn_in}]
    else
      objectives
    end
  end

  defp bindings(_, _, _, _), do: []

  # The final evidence and payout are one turn-in action, never a separate
  # dialogue mutation. A completed handover can still be reviewed read-only.
  defp objective_bindings(%{event: "settlement"} = objective, state, _previous) do
    if state.status == :completed and done?(state, objective.id),
      do: [{:review, objective.contact}],
      else: []
  end

  # Combat outcomes never become station or remote dialogue actions.
  defp objective_bindings(%{event: "combat_resolved"}, _state, _previous), do: []

  defp objective_bindings(objective, state, previous) do
    cond do
      done?(state, objective.id) ->
        kind = if objective.event == "fee_confirmed", do: :review_fee, else: :review
        [{kind, objective.contact}]

      state.status != :active or not Enum.all?(objective.requires, &done?(state, &1)) ->
        []

      objective.event == "dialogue" ->
        [{:dialogue, objective.contact}]

      objective.event == "fee_confirmed" ->
        if previous == {:fee_preview, objective.fee.preview},
          do: [{:fee_confirmed, objective.contact}],
          else: [{:fee_preview, objective.fee.preview}]

      true ->
        []
    end
  end

  defp done?(state, id), do: MapSet.member?(state.completed, id)
  defp in_scope?(:global, _station), do: true
  defp in_scope?({:system, id}, station), do: String.starts_with?(station, id <> ":")
  defp in_scope?({:station, id}, station), do: station == id
  defp in_scope?(_, _), do: false
end
