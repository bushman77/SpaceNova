defmodule SpaceNova.Quest.Campaign do
  @moduledoc """
  Validates one declarative main-story mission against an NPC snapshot.
  This is content validation, not an acceptance or gameplay authorization API.
  """

  alias SpaceNova.Quest.{CombatObjective, Registry}

  def validate(
        %{
          id: id,
          chapter: chapter,
          revision: revision,
          title: title,
          prerequisite: prerequisite,
          offer: offer,
          accept: accept,
          turn_in: turn_in,
          objectives: objectives,
          reward_credits: reward,
          presentation: presentation
        } = mission,
        registry
      )
      when map_size(mission) == 11 and is_integer(revision) and revision > 0 and
             is_integer(reward) and reward > 0 and is_list(objectives) do
    cond do
      not Enum.all?([id, chapter, title], &text?/1) ->
        {:error, :invalid_identity}

      not String.starts_with?(id, chapter <> ".") ->
        {:error, :invalid_mission_id}

      not presentation?(presentation) ->
        {:error, :invalid_presentation}

      not prerequisite?(prerequisite, chapter) ->
        {:error, :invalid_prerequisite}

      not Enum.all?([offer, accept, turn_in], &contact?/1) ->
        {:error, :invalid_contact}

      contact_identity(offer) != contact_identity(accept) ->
        {:error, :accept_contact_mismatch}

      objectives == [] or not Enum.all?(objectives, &objective?/1) ->
        {:error, :invalid_objective}

      not unique?(Enum.map(objectives, & &1.id)) ->
        {:error, :duplicate_objective}

      not unique?(Enum.map(objectives, & &1.evidence)) ->
        {:error, :duplicate_evidence}

      not dependencies_known?(objectives) ->
        {:error, :unknown_dependency}

      not acyclic?(objectives, MapSet.new()) ->
        {:error, :cyclic_dependency}

      not unique?(for objective <- objectives, objective.event == "combat_resolved", do: objective.combat) ->
        {:error, :duplicate_combat_binding}

      not valid_settlement?(mission) ->
        {:error, :invalid_settlement_objective}

      total_fees(objectives) > reward ->
        {:error, :fee_exceeds_reward}

      true ->
        contacts =
          [offer, accept, turn_in] ++
            Enum.flat_map(objectives, &objective_contacts/1)

        cond do
          not unique?(contacts) -> {:error, :duplicate_binding}
          true -> validate_contacts(contacts, registry)
        end
    end
  end

  def validate(_, _), do: {:error, :invalid_mission}

  defp presentation?(
         %{
           chapter_title: title,
           speaker: speaker,
           station: station,
           available: available,
           active: active,
           ready: ready,
           completed: completed
         } = content
       )
       when map_size(content) == 7 do
    Enum.all?([title, speaker, station], &text?/1) and
      Enum.all?([available, active, ready, completed], &prompt?/1)
  end

  defp presentation?(_), do: false

  defp prompt?(%{text: text, objective: objective} = prompt) when map_size(prompt) == 2,
    do: text?(text) and text?(objective)

  defp prompt?(_), do: false

  defp prerequisite?(
         %{chapter: previous, flags: flags, receipts: receipts} = requirement,
         chapter
       )
       when map_size(requirement) == 3 do
    text?(previous) and previous != chapter and nonempty_ids?(flags) and
      nonempty_ids?(receipts)
  end

  # A scripted successor requires one exact mission in its own chapter,
  # its committed evidence and its immutable once-only reward receipt.
  defp prerequisite?(
         %{mission_id: id, chapter: chapter, flags: flags, receipts: [id]} = requirement,
         chapter
       )
       when map_size(requirement) == 4 do
    text?(id) and String.starts_with?(id, chapter <> ".") and nonempty_ids?(flags)
  end

  defp prerequisite?(_, _), do: false

  @doc "Validate the complete scripted mission dependency graph."
  def validate_sequence(missions) do
    by_id = Enum.group_by(missions, & &1.id)

    with :ok <-
           Enum.reduce_while(missions, :ok, fn mission, :ok ->
             case mission.prerequisite do
               %{mission_id: id, chapter: chapter, flags: flags} ->
                 case Map.get(by_id, id) do
                   [%{chapter: ^chapter} = previous] ->
                     evidence = MapSet.new(previous.objectives, & &1.evidence)

                     if MapSet.subset?(MapSet.new(flags), evidence),
                       do: {:cont, :ok},
                       else: {:halt, {:error, {:unknown_mission_evidence, mission.id}}}

                   _ ->
                     {:halt, {:error, {:unknown_or_ambiguous_mission_dependency, mission.id}}}
                 end

               _ ->
                 {:cont, :ok}
             end
           end) do
      if sequence_acyclic?(missions, MapSet.new()),
        do: :ok,
        else: {:error, :cyclic_mission_dependency}
    end
  end

  defp sequence_acyclic?([], _done), do: true

  defp sequence_acyclic?(remaining, done) do
    {ready, waiting} =
      Enum.split_with(remaining, fn
        %{prerequisite: %{mission_id: id}} -> MapSet.member?(done, id)
        _ -> true
      end)

    ready != [] and sequence_acyclic?(waiting, Enum.reduce(ready, done, &MapSet.put(&2, &1.id)))
  end

  @doc "Depth within a validated sequence, for completed-mission presentation."
  def sequence_depth(%{prerequisite: %{mission_id: id}}, missions) do
    case Enum.find(missions, &(&1.id == id)) do
      nil -> 0
      previous -> 1 + sequence_depth(previous, missions)
    end
  end

  def sequence_depth(_, _), do: 0

  defp objective?(
         %{id: id, evidence: evidence, requires: requires, event: event, contact: contact} =
           objective
       )
       when map_size(objective) == 5 and event in ["dialogue", "settlement"] do
    text?(id) and text?(evidence) and ids?(requires) and contact?(contact)
  end

  defp objective?(
         %{
           id: id,
           evidence: evidence,
           requires: requires,
           event: "fee_confirmed",
           contact: contact,
           fee: %{credits: credits, insufficient_funds: "advance", preview: preview} = fee
         } = objective
       )
       when map_size(objective) == 6 and map_size(fee) == 3 and is_integer(credits) and
              credits > 0 do
    text?(id) and text?(evidence) and ids?(requires) and contact?(contact) and
      contact?(preview) and contact_identity(contact) == contact_identity(preview)
  end

  defp objective?(
         %{
           id: id,
           evidence: evidence,
           requires: requires,
           event: "combat_resolved",
           combat: combat,
           label: label
         } = objective
       )
       when map_size(objective) == 6 do
    text?(id) and text?(evidence) and ids?(requires) and text?(label) and
      CombatObjective.valid_binding?(combat)
  end

  defp objective?(_), do: false

  defp contact?(%{station: station, npc: npc, topic: topic} = contact)
       when map_size(contact) == 3 do
    Enum.all?([station, npc, topic], &text?/1)
  end

  defp contact?(_), do: false
  defp contact_identity(contact), do: {contact.station, contact.npc}

  @doc "An optional final objective is collected by the mission's turn-in event itself."
  def settlement_objective(mission),
    do: Enum.find(mission.objectives, &(&1.event == "settlement"))

  defp valid_settlement?(mission) do
    case Enum.filter(mission.objectives, &(&1.event == "settlement")) do
      [] ->
        true

      [final] ->
        others = mission.objectives |> Enum.reject(&(&1.id == final.id)) |> Enum.map(& &1.id)

        final.contact == mission.turn_in and
          MapSet.new(final.requires) == MapSet.new(others)

      _ ->
        false
    end
  end

  # The settlement contact is already indexed by turn_in, not by a second
  # distinct binding. All other duplicate contacts remain invalid.
  defp objective_contacts(%{event: event}) when event in ["settlement", "combat_resolved"],
    do: []
  defp objective_contacts(%{contact: contact, fee: %{preview: preview}}), do: [preview, contact]
  defp objective_contacts(%{contact: contact}), do: [contact]

  defp validate_contacts(contacts, registry) do
    Enum.reduce_while(contacts, :ok, fn contact, :ok ->
      case Registry.topic(registry, contact.station, contact.npc, contact.topic) do
        {:ok, _} -> {:cont, :ok}
        :error -> {:halt, {:error, {:unknown_topic, contact}}}
      end
    end)
  end

  defp dependencies_known?(objectives) do
    ids = MapSet.new(Enum.map(objectives, & &1.id))
    Enum.all?(objectives, &MapSet.subset?(MapSet.new(&1.requires), ids))
  end

  defp acyclic?([], _done), do: true

  defp acyclic?(remaining, done) do
    {ready, waiting} =
      Enum.split_with(remaining, &MapSet.subset?(MapSet.new(&1.requires), done))

    ready != [] and acyclic?(waiting, Enum.reduce(ready, done, &MapSet.put(&2, &1.id)))
  end

  defp total_fees(objectives) do
    Enum.reduce(objectives, 0, fn
      %{fee: %{credits: credits}}, total -> total + credits
      _, total -> total
    end)
  end

  defp nonempty_ids?(values), do: ids?(values) and values != []
  defp ids?(values) when is_list(values), do: Enum.all?(values, &text?/1) and unique?(values)
  defp ids?(_), do: false
  defp unique?(values), do: length(values) == MapSet.size(MapSet.new(values))
  defp text?(value) when is_binary(value), do: String.valid?(value) and String.trim(value) != ""
  defp text?(_), do: false
end
