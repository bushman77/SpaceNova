defmodule SpaceNova.Quest.Combat do
  @moduledoc """
  Internal orchestration of private quest encounters. The authenticated World
  adapter supplies fresh server navigation, staging and settlement callbacks.
  This module is never dispatched directly from a client message.
  """

  alias Core.Universe.StoryTraffic
  alias SpaceNova.Quest.{Catalog, CombatObjective, Event, Persistence}

  def active_catalog do
    if Application.get_env(:spacenova, :scripted_quests_enabled, false) == true,
      do: Catalog.snapshot()
  end

  # Only the new interception is owned here. Breaker-09 remains owned by
  # the legacy Leaked Routes engine.
  def available? do
    case active_catalog() do
      %{missions: missions} -> Enum.any?(missions, &(objectives(&1) != []))
      _ -> false
    end
  end

  @doc "Reconcile an outstanding attempt or authorize and stage a fresh voyage."
  def advance(catalog, pilot, navigation, stage, receipt) when is_map(catalog) do
    candidates = candidates(catalog, pilot)
    armed = Enum.find(candidates, fn {_, _, _, attempt} -> match?(%{status: :armed}, attempt) end)

    if armed do
      reconcile(catalog, pilot, navigation, armed, receipt)
    else
      Enum.find_value(candidates, :ignored, fn {mission, objective, state, attempt} ->
        with true <- ready?(objective, state),
             {:ok, script} <- CombatObjective.script(objective.combat.script),
             true <- StoryTraffic.intercept_route?(script, navigation),
             voyage when is_integer(voyage) and voyage > 0 <- navigation.voyage_number,
             true <- fresh?(attempt, voyage) do
          id = StoryTraffic.intercept_id(pilot, script, voyage)

          case record(catalog, pilot, mission, objective, id, voyage, :combat_armed, :armed) do
            {:ok, _, []} ->
              case stage.(script, voyage) do
                {:ok, %{pending_encounter: %{id: ^id}}} ->
                  :staged

                _ ->
                  record(catalog, pilot, mission, objective, id, voyage,
                    :combat_failed, :encounter_lost)
              end

            result ->
              result
          end
        else
          _ -> nil
        end
      end)
    end
  end

  def advance(_, _, _, _, _), do: :ignored

  defp reconcile(catalog, pilot, navigation, {mission, objective, _, attempt}, receipt) do
    %{encounter_id: id, voyage_number: voyage} = attempt

    # Never retire an attempt while any tactical/strategic hold remains.
    # World additionally checks for frozen map cleanup before calling.
    if navigation.pending_encounter == nil and navigation.tactical_encounter == nil do
      case receipt.(id) do
        %{outcome: outcome, report: report} ->
          case verified_report?(pilot, objective, id, outcome, report) do
            true -> finish(catalog, pilot, mission, objective, id, voyage, outcome)
            false -> record(catalog, pilot, mission, objective, id, voyage,
                       :combat_failed, :encounter_lost)
          end

        _ ->
          record(catalog, pilot, mission, objective, id, voyage, :combat_failed, :encounter_lost)
      end
    else
      :ignored
    end
  end

  @doc "Persist a map-verified tactical result before its transient lease is removed."
  def settle(catalog, pilot, id, outcome, report) when is_map(catalog) do
    candidates(catalog, pilot)
    |> Enum.find_value(:ignored, fn {mission, objective, _, attempt} ->
      case attempt do
        %{encounter_id: ^id, voyage_number: voyage, status: :armed} ->
          if verified_report?(pilot, objective, id, outcome, report) do
            finish(catalog, pilot, mission, objective, id, voyage, outcome)
          else
            {:error, :quest_combat_report_mismatch}
          end

        _ ->
          nil
      end
    end)
  end

  def settle(_, _, _, _, _), do: :ignored

  defp verified_report?(pilot, objective, id, outcome,
         %{encounter_id: id, contact_id: contact, voyage_number: voyage})
       when outcome in [:victory, :surrender, :retreat, :defeat, :escaped] do
    with {:ok, script} <- CombatObjective.script(objective.combat.script) do
      contact == StoryTraffic.contact_id(pilot, script) and
        CombatObjective.valid_identity?(objective.combat, pilot, id, voyage)
    else
      _ -> false
    end
  end

  defp verified_report?(_, _, _, _, _), do: false

  defp finish(catalog, pilot, mission, objective, id, voyage, outcome) do
    kind = if outcome in [:victory, :surrender], do: :combat_resolved, else: :combat_failed
    record(catalog, pilot, mission, objective, id, voyage, kind, outcome)
  end

  defp record(catalog, pilot, mission, objective, id, voyage, kind, outcome) do
    Persistence.record(catalog.index, %Event{
      id: id,
      kind: kind,
      pilot_id: pilot,
      mission_id: mission.id,
      revision: mission.revision,
      system_id: "sol",
      contact: objective.combat,
      combat: %{voyage_number: voyage, outcome: outcome}
    })
  end

  defp objectives(mission) do
    Enum.filter(mission.objectives, fn
      %{event: "combat_resolved", combat: %{script: "following_money_intercept"}} -> true
      _ -> false
    end)
  end

  defp candidates(catalog, pilot) do
    Enum.flat_map(catalog.missions, fn mission ->
      case objectives(mission) do
        [] ->
          []

        objectives ->
          case Persistence.load(mission, pilot) do
            {:ok, %{status: :active} = state} ->
              Enum.map(objectives, &{mission, &1, state, Map.get(state.attempts, &1.id)})

            _ ->
              []
          end
      end
    end)
  end

  defp ready?(objective, state) do
    not MapSet.member?(state.completed, objective.id) and
      Enum.all?(objective.requires, &MapSet.member?(state.completed, &1))
  end

  defp fresh?(nil, _voyage), do: true
  defp fresh?(%{status: :failed, voyage_number: previous}, voyage), do: voyage > previous
  defp fresh?(_, _), do: false
end
