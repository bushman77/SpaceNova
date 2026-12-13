defmodule SpaceNova.Quest.Engine do
  @moduledoc """
  Pure transitions over a validated mission and server-owned state.

  The caller supplies verified Event structs and fresh authoritative facts.
  No database or simulation I/O, account updates, or runtime authorization
  happens here. Optional diagnostic logging does not affect transitions.
  A successful result is only a proposal until atomically persisted.
  """

  import Kernel, except: [apply: 3]
  require Logger

  alias SpaceNova.Quest.{Campaign, Effect, Event, State}

  def apply(mission, state, event, facts \\ %{})

  def apply(
        %{id: id, revision: revision} = mission,
        %State{mission_id: id, revision: revision} = state,
        %Event{} = event,
        facts
      )
      when is_map(facts) do
    cond do
      not State.matches?(state, event) -> ignore(:state_mismatch, event)
      MapSet.member?(state.processed, event.id) -> ignore(:duplicate_event, event)
      true -> transition(mission, state, event, facts)
    end
  end

  def apply(_, _, event, _), do: ignore(:invalid_transition_input, event)

  defp transition(
         mission,
         %State{status: :available} = state,
         %Event{kind: :accept} = event,
         facts
       ) do
    cond do
      event.contact != mission.accept ->
        ignore(:wrong_contact, event)

      Map.get(facts, :pilot_id) != event.pilot_id ->
        ignore(:insufficient_facts, event)

      not eligible?(mission.prerequisite, Map.get(facts, :prerequisite)) ->
        ignore(:unmet_prerequisite, event)

      true ->
        commit(%{state | status: :active}, event, [])
    end
  end

  defp transition(
         mission,
         %State{status: :active} = state,
         %Event{kind: :turn_in} = event,
         _facts
       ) do
    cond do
      event.contact != mission.turn_in ->
        ignore(:wrong_contact, event)

      not ready_to_settle?(mission, state) ->
        ignore(:outstanding_objectives, event)

      true ->
        state =
          case Campaign.settlement_objective(mission) do
            nil -> state
            objective -> mark(state, objective)
          end

        reward = Effect.reward(mission.id, mission.reward_credits, state.funding)
        commit(%{state | status: :completed}, event, [reward])
    end
  end

  defp transition(mission, %State{status: :active} = state, %Event{kind: kind} = event, facts)
       when kind in [:dialogue, :fee_confirmed, :combat_armed, :combat_failed, :combat_resolved] do
    objective = Enum.find(mission.objectives, &matches_objective?(&1, event))

    cond do
      is_nil(objective) ->
        ignore(:wrong_contact_or_action, event)

      done?(state, objective.id) ->
        ignore(:objective_already_completed, event)

      not Enum.all?(objective.requires, &done?(state, &1)) ->
        ignore(:objective_dependencies_unmet, event)

      true ->
        complete_objective(state, event, objective, facts)
    end
  end

  # Offers, previews, declines and all completed instances are read-only.
  defp transition(_, _, event, _), do: ignore(:status_or_read_only_action, event)

  defp complete_objective(state, event, %{event: "dialogue"} = objective, _facts) do
    commit(mark(state, objective), event, [])
  end

  # Persist the exact authorized voyage before staging. Failure closes that
  # attempt, but never removes earlier evidence. A later voyage can rearm.
  # Lifecycle events are not added to the objective completion event history.
  defp complete_objective(state, event, %{event: "combat_resolved"} = objective, _facts) do
    voyage = event.combat.voyage_number
    id = event.id
    attempt = Map.get(state.attempts, objective.id)

    case {event.kind, attempt} do
      {:combat_armed, nil} ->
        store_attempt(state, objective.id, id, voyage, :armed)

      {:combat_armed, %{status: :failed, voyage_number: previous}} when voyage > previous ->
        store_attempt(state, objective.id, id, voyage, :armed)

      {:combat_failed, %{status: :armed, encounter_id: ^id, voyage_number: ^voyage}} ->
        store_attempt(state, objective.id, id, voyage, :failed)

      {:combat_resolved, %{status: :armed, encounter_id: ^id, voyage_number: ^voyage}} ->
        {:ok, next, []} = store_attempt(state, objective.id, id, voyage, :resolved)
        commit(mark(next, objective), event, [])

      _ ->
        ignore(:combat_attempt_mismatch, event)
    end
  end

  defp complete_objective(state, event, %{event: "fee_confirmed"} = objective, facts) do
    case {Map.get(facts, :pilot_id), Map.get(facts, :credit_balance)} do
      {pilot_id, balance}
      when pilot_id == event.pilot_id and is_integer(balance) and balance >= 0 ->
        fee = Effect.fee(objective.id, objective.fee.credits, balance)
        funding = Map.put(state.funding, objective.id, %{mode: fee.mode, credits: fee.credits})
        commit(mark(%{state | funding: funding}, objective), event, [fee])

      _ ->
        ignore(:insufficient_facts, event)
    end
  end

  defp store_attempt(state, objective_id, encounter_id, voyage, status) do
    attempt = %{encounter_id: encounter_id, voyage_number: voyage, status: status}
    {:ok, %{state | attempts: Map.put(state.attempts, objective_id, attempt)}, []}
  end

  # Observability only; no logging result participates in a domain decision.
  defp ignore(reason, event) do
    if SpaceNova.Quest.Station.enabled?() do
      metadata =
        if is_struct(event, Event),
          do: [pilot_id: event.pilot_id, mission_id: event.mission_id, event_kind: event.kind],
          else: []

      Logger.debug("Quest transition ignored: #{reason}", [quest_reason: reason] ++ metadata)
    end

    :ignored
  end

  defp mark(state, objective) do
    %{
      state
      | completed: MapSet.put(state.completed, objective.id),
        evidence: MapSet.put(state.evidence, objective.evidence)
    }
  end

  defp commit(state, event, effects),
    do: {:ok, %{state | processed: MapSet.put(state.processed, event.id)}, effects}

  @doc "True when every objective other than the atomic hand-in objective is complete."
  def ready_to_settle?(mission, state) do
    Enum.all?(mission.objectives, fn objective ->
      objective.event == "settlement" or done?(state, objective.id)
    end)
  end

  defp done?(state, id), do: MapSet.member?(state.completed, id)

  defp matches_objective?(%{event: "combat_resolved", combat: binding}, %Event{
         kind: kind,
         contact: binding
       })
       when kind in [:combat_armed, :combat_failed, :combat_resolved],
       do: true

  defp matches_objective?(%{event: kind, contact: contact}, %Event{
         kind: event_kind,
         contact: contact
       }),
       do: matches_kind?(kind, event_kind)

  defp matches_objective?(_, _), do: false

  defp matches_kind?("dialogue", :dialogue), do: true
  defp matches_kind?("fee_confirmed", :fee_confirmed), do: true
  defp matches_kind?(_, _), do: false

  @doc "Checks previously read prerequisite facts; not a substitute for transactional authorization."
  def eligible?(
        %{mission_id: id, chapter: chapter, flags: required, receipts: expected},
        %{mission_id: id, chapter: chapter, complete: true, flags: flags, receipts: receipts}
      )
      when is_map(flags) and is_list(receipts) do
    Enum.all?(required, &(Map.get(flags, &1) == true)) and
      Enum.all?(expected, &(&1 in receipts))
  end

  def eligible?(
        %{chapter: chapter, flags: required, receipts: expected} = requirement,
        %{chapter: chapter, complete: true, skipped: false, flags: flags, receipts: receipts}
      )
      when map_size(requirement) == 3 and is_map(flags) and is_list(receipts) do
    Enum.all?(required, &(Map.get(flags, &1) == true)) and
      Enum.all?(expected, &(&1 in receipts))
  end

  def eligible?(_, _), do: false
end
