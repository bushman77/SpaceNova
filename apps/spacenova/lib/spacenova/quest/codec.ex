defmodule SpaceNova.Quest.Codec do
  @moduledoc "Explicit JSON-compatible encoding; rejects inconsistent or incompatible saved state."

  require Logger
  alias SpaceNova.Quest.{Campaign, CombatObjective, Instance, State}

  def encode(%State{} = state) do
    {scope_kind, scope_id} = encode_scope(state.scope)

    %{
      user_id: elem(state.owner, 1),
      mission_id: state.mission_id,
      revision: state.revision,
      status: Atom.to_string(state.status),
      scope_kind: scope_kind,
      scope_id: scope_id,
      data: encode_attempts(%{
        "completed" => Enum.sort(state.completed),
        "evidence" => Enum.sort(state.evidence),
        "processed" => Enum.sort(state.processed),
        "funding" =>
          Map.new(state.funding, fn {id, fee} ->
            {id, %{"mode" => Atom.to_string(fee.mode), "credits" => fee.credits}}
          end)
      }, state.attempts)
    }
  end

  # Leave non-combat instances in their original four-key representation.
  defp encode_attempts(data, attempts) when map_size(attempts) == 0, do: data

  defp encode_attempts(data, attempts) do
    Map.put(data, "attempts", Map.new(attempts, fn {objective, attempt} ->
      {objective, %{
        "encounter_id" => attempt.encounter_id,
        "voyage_number" => attempt.voyage_number,
        "status" => Atom.to_string(attempt.status)
      }}
    end))
  end

  @doc """
  Restore compatible saved facts under the current revision. A forward revision
  is persisted only by the next successful transaction; reads never rewrite
  receipts or reset progress. Downgrades and incompatible facts fail closed.
  """
  def decode(%Instance{} = row, mission) do
    with true <- row.mission_id == mission.id,
         true <-
           is_integer(row.revision) and row.revision > 0 and row.revision <= mission.revision,
         {:ok, scope} <- decode_scope(row.scope_kind, row.scope_id),
         {:ok, state} <- State.new(mission, row.user_id, scope),
         {:ok, status} <- decode_status(row),
         {:ok, completed, evidence, processed, funding, attempts} <- decode_data(row.data),
         true <- consistent?(mission, status, completed, evidence, processed, funding),
         true <- consistent_attempts?(mission, row.user_id, completed, processed, attempts) do
      {:ok,
       %{
         state
         | status: status,
           completed: completed,
           evidence: evidence,
           processed: processed,
           funding: funding,
           attempts: attempts
       }}
    else
      _ ->
        reason =
          if row.mission_id == mission.id and row.revision != mission.revision,
            do: :incompatible_quest_revision,
            else: :invalid_saved_state

        Logger.warning("Quest state cannot be restored: #{reason}",
          pilot_id: row.user_id,
          mission_id: row.mission_id,
          quest_reason: reason,
          saved_revision: row.revision,
          content_revision: mission.revision
        )

        {:error, reason}
    end
  end

  defp encode_scope(:global), do: {"global", nil}
  defp encode_scope({kind, id}) when kind in [:system, :station], do: {Atom.to_string(kind), id}

  defp decode_scope("global", nil), do: {:ok, :global}
  defp decode_scope("system", id), do: {:ok, {:system, id}}
  defp decode_scope("station", id), do: {:ok, {:station, id}}
  defp decode_scope(_, _), do: :error

  defp decode_status(%Instance{status: "active", accepted_at: %DateTime{}, completed_at: nil}),
    do: {:ok, :active}

  defp decode_status(%Instance{
         status: "completed",
         accepted_at: %DateTime{} = accepted,
         completed_at: %DateTime{} = completed
       }) do
    if DateTime.compare(completed, accepted) in [:eq, :gt], do: {:ok, :completed}, else: :error
  end

  defp decode_status(_), do: :error

  defp decode_data(
         %{
           "completed" => completed,
           "evidence" => evidence,
           "processed" => processed,
           "funding" => funding
         } = data
       )
       when map_size(data) == 4 and is_map(funding) do
    with {:ok, completed} <- decode_set(completed),
         {:ok, evidence} <- decode_set(evidence),
         {:ok, processed} <- decode_set(processed),
         {:ok, funding} <- decode_funding(funding) do
      {:ok, completed, evidence, processed, funding, %{}}
    end
  end

  defp decode_data(%{"attempts" => raw} = data) when map_size(data) == 5 and is_map(raw) do
    with {:ok, completed, evidence, processed, funding, %{}} <-
           decode_data(Map.delete(data, "attempts")),
         {:ok, attempts} <- decode_attempts(raw) do
      {:ok, completed, evidence, processed, funding, attempts}
    end
  end

  defp decode_data(_), do: :error

  defp decode_attempts(raw) do
    Enum.reduce_while(raw, {:ok, %{}}, fn
      {id, %{"encounter_id" => encounter_id, "voyage_number" => voyage, "status" => status} = attempt},
      {:ok, acc}
      when map_size(attempt) == 3 and is_integer(voyage) and voyage > 0 and
             status in ["armed", "failed", "resolved"] ->
        if text?(id) and text?(encounter_id) do
          status = case status do
            "armed" -> :armed
            "failed" -> :failed
            "resolved" -> :resolved
          end

          decoded = %{encounter_id: encounter_id, voyage_number: voyage, status: status}
          {:cont, {:ok, Map.put(acc, id, decoded)}}
        else
          {:halt, :error}
        end

      _, _ ->
        {:halt, :error}
    end)
  end

  defp consistent_attempts?(mission, pilot_id, completed, processed, attempts) do
    objectives = for %{event: "combat_resolved"} = objective <- mission.objectives,
      into: %{}, do: {objective.id, objective}

    Enum.all?(attempts, fn {id, attempt} ->
      case Map.get(objectives, id) do
        nil ->
          false

        objective ->
          CombatObjective.valid_identity?(objective.combat, pilot_id,
            attempt.encounter_id, attempt.voyage_number) and
            Enum.all?(objective.requires, &MapSet.member?(completed, &1)) and
            (attempt.status == :resolved) == MapSet.member?(completed, id) and
            (attempt.status == :resolved) == MapSet.member?(processed, attempt.encounter_id)
      end
    end) and
      Enum.all?(objectives, fn {id, _} ->
        not MapSet.member?(completed, id) or match?(%{status: :resolved}, Map.get(attempts, id))
      end)
  end

  defp decode_set(values) when is_list(values) do
    set = MapSet.new(values)

    if Enum.all?(values, &text?/1) and MapSet.size(set) == length(values),
      do: {:ok, set},
      else: :error
  end

  defp decode_set(_), do: :error

  defp decode_funding(funding) do
    Enum.reduce_while(funding, {:ok, %{}}, fn
      {id, %{"mode" => mode, "credits" => credits} = fee}, {:ok, acc}
      when map_size(fee) == 2 and mode in ["debit", "advance"] and is_integer(credits) and
             credits > 0 ->
        if text?(id) do
          mode = if mode == "debit", do: :debit, else: :advance
          {:cont, {:ok, Map.put(acc, id, %{mode: mode, credits: credits})}}
        else
          {:halt, :error}
        end

      _, _ ->
        {:halt, :error}
    end)
  end

  defp consistent?(mission, status, completed, evidence, processed, funding) do
    objectives = Enum.filter(mission.objectives, &MapSet.member?(completed, &1.id))
    expected_ids = MapSet.new(Enum.map(objectives, & &1.id))
    expected_evidence = MapSet.new(Enum.map(objectives, & &1.evidence))
    fees = for %{id: id, fee: %{credits: credits}} <- objectives, into: %{}, do: {id, credits}
    settlement = Campaign.settlement_objective(mission)
    separate_turn_in = status == :completed and is_nil(settlement)
    expected_events = 1 + length(objectives) + if(separate_turn_in, do: 1, else: 0)

    completed == expected_ids and evidence == expected_evidence and
      Enum.all?(objectives, &MapSet.subset?(MapSet.new(&1.requires), completed)) and
      (status != :completed or length(objectives) == length(mission.objectives)) and
      (status == :completed or is_nil(settlement) or
         not MapSet.member?(completed, settlement.id)) and
      MapSet.size(processed) >= expected_events and
      Map.new(funding, fn {id, fee} -> {id, fee.credits} end) == fees
  end

  defp text?(value) when is_binary(value), do: String.valid?(value) and String.trim(value) != ""
  defp text?(_), do: false
end
