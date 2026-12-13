defmodule SpaceNova.Quest.Persistence do
  @moduledoc """
  Internal personal mission settlement. Takes a server-owned validated Router
  index and a verified Event, never raw client payloads or arbitrary definitions.
  No World/Channel integration or post-commit publication is provided here.
  """
  import Ecto.Query
  require Logger

  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.Quest.{Codec, Engine, Event, Instance, Router, State}
  alias SpaceNova.{Repo, Story}
  alias SpaceNova.Story.{Progress, Prologue, Reward}

  def record(index, %Event{} = event) when is_map(index) do
    key = {event.mission_id, event.revision, event.kind, event.contact}

    with true <- Event.valid?(event),
         {:ok, mission} <- Map.fetch(index, key) do
      case Repo.transaction(fn -> settle(index, mission, event) end) do
        {:ok, :ignored} ->
          :ignored

        {:ok, result} ->
          result

        {:error, reason} ->
          label = if is_atom(reason), do: reason, else: :transaction_failure

          Logger.warning("Quest transaction rolled back: #{label}",
            quest_reason: label,
            pilot_id: event.pilot_id,
            mission_id: event.mission_id,
            event_kind: event.kind
          )

          {:error, reason}
      end
    else
      _ ->
        if SpaceNova.Quest.Station.enabled?() do
          Logger.debug("Quest event not routed for settlement",
            quest_reason: :invalid_event_or_index_miss,
            pilot_id: event.pilot_id,
            mission_id: event.mission_id,
            event_kind: event.kind
          )
        end

        :ignored
    end
  end

  def record(_, _), do: :ignored

  @doc "Read-only restoration using a validated definition. No new row is created."
  def load(mission, pilot_id) do
    case Repo.get_by(Instance, user_id: pilot_id, mission_id: mission.id) do
      nil -> State.new(mission, pilot_id)
      row -> Codec.decode(row, mission)
    end
  end

  defp settle(index, mission, event) do
    pilot_id = event.pilot_id
    # Match legacy Story's prologue-first lock ordering. Serialize all quest
    # transitions for this pilot, including first acceptance (no instance yet).
    with {%Progress{}, :missing_prologue} <-
           {lock_progress(pilot_id, Prologue.chapter()), :missing_prologue},
         {:ok, prior} <- lock_legacy_prerequisite(pilot_id, mission.prerequisite),
         {%PlayerAccount{} = account, :missing_account} <-
           {lock_account(pilot_id), :missing_account} do
      row = lock_instance(pilot_id, mission.id)

      state =
        case if(row, do: Codec.decode(row, mission), else: State.new(mission, pilot_id)) do
          {:ok, state} -> state
          {:error, reason} -> Repo.rollback(reason)
        end

      check_receipt!(state, pilot_id)

      facts = %{
        pilot_id: pilot_id,
        credit_balance: account.credits,
        prerequisite: prerequisite_facts(prior, pilot_id, mission.prerequisite, index, true)
      }

      with {:ok, ^mission, ^state} <- Router.route(index, event, %{State.key(state) => state}),
           {:ok, next, effects} <- Engine.apply(mission, state, event, facts) do
        Enum.each(effects, &apply_effect!(pilot_id, mission, next, &1))
        save!(row, next)
        {:ok, next, effects}
      else
        :ignored -> :ignored
      end
    else
      {_, :missing_account} ->
        Repo.rollback(:missing_account)

      {_, reason} ->
        if SpaceNova.Quest.Station.enabled?() do
          Logger.debug("Quest settlement declined: #{reason}",
            quest_reason: reason,
            pilot_id: pilot_id,
            mission_id: mission.id,
            event_kind: event.kind
          )
        end

        :ignored
    end
  end

  @doc "Read-only eligibility facts; settlement always recomputes them under the existing locks."
  def prerequisite(mission, pilot_id, index \\ %{}) do
    requirement = mission.prerequisite

    prior =
      if not Map.has_key?(requirement, :mission_id),
        do: Repo.get_by(Progress, user_id: pilot_id, chapter: requirement.chapter)

    prerequisite_facts(prior, pilot_id, requirement, index, false)
  end

  @doc "Read the actual immutable mission payout, not the authored gross amount."
  def reward_receipt(mission, pilot_id),
    do: Repo.get_by(Reward, user_id: pilot_id, reward_id: mission.id)

  # The prologue and account locks serialize scripted settlement for a pilot.
  # Scripted dependencies are checked after the account lock, without creating
  # a legacy chapter row or acquiring a different pilot's locks.
  defp lock_legacy_prerequisite(_pilot_id, %{mission_id: _}), do: {:ok, nil}

  defp lock_legacy_prerequisite(pilot_id, requirement) do
    case lock_progress(pilot_id, requirement.chapter) do
      %Progress{} = prior -> {:ok, prior}
      nil -> {:error, :missing_prerequisite}
    end
  end

  defp prerequisite_facts(_prior, pilot_id, %{mission_id: id} = requirement, index, lock?) do
    previous =
      Enum.find_value(index, fn
        {{^id, _, :accept, _}, definition} -> definition
        _ -> nil
      end)

    row =
      if lock?,
        do: lock_instance(pilot_id, id),
        else: Repo.get_by(Instance, user_id: pilot_id, mission_id: id)

    with %{chapter: chapter} <- previous,
         true <- chapter == requirement.chapter,
         %Instance{completed_at: %DateTime{}} <- row,
         {:ok, %State{status: :completed, owner: {:player, ^pilot_id}} = state} <-
           Codec.decode(row, previous) do
      %{
        mission_id: id,
        chapter: chapter,
        complete: true,
        flags: Map.new(state.evidence, &{&1, true}),
        receipts: prerequisite_receipts(pilot_id, requirement.receipts)
      }
    else
      _ -> nil
    end
  end

  defp prerequisite_facts(nil, _pilot_id, _requirement, _index, _lock?), do: nil

  defp prerequisite_facts(prior, pilot_id, requirement, _index, _lock?) do
    public = Story.public(prior)

    %{
      chapter: prior.chapter,
      complete: public.chapter == prior.chapter and public.complete,
      skipped: prior.skipped,
      flags: prior.flags || %{},
      receipts: prerequisite_receipts(pilot_id, requirement.receipts)
    }
  end

  defp lock_progress(pilot_id, chapter) do
    Repo.one(
      from p in Progress,
        where: p.user_id == ^pilot_id and p.chapter == ^chapter,
        lock: "FOR UPDATE"
    )
  end

  defp lock_account(pilot_id) do
    Repo.one(from a in PlayerAccount, where: a.id == ^pilot_id, lock: "FOR UPDATE")
  end

  defp lock_instance(pilot_id, mission_id) do
    Repo.one(
      from q in Instance,
        where: q.user_id == ^pilot_id and q.mission_id == ^mission_id,
        lock: "FOR UPDATE"
    )
  end

  defp prerequisite_receipts(pilot_id, ids) do
    Repo.all(
      from r in Reward,
        where: r.user_id == ^pilot_id and r.reward_id in ^ids,
        select: r.reward_id
    )
  end

  defp check_receipt!(state, pilot_id) do
    exists =
      Repo.exists?(
        from r in Reward,
          where: r.user_id == ^pilot_id and r.reward_id == ^state.mission_id
      )

    if exists != (state.status == :completed), do: Repo.rollback(:inconsistent_reward_receipt)
  end

  defp save!(row, next) do
    now = DateTime.utc_now()
    attrs = Codec.encode(next)
    attrs = Map.put(attrs, :completed_at, if(next.status == :completed, do: now, else: nil))

    if row do
      Repo.update!(Ecto.Changeset.change(row, attrs))
    else
      attrs = Map.put(attrs, :accepted_at, now)
      Repo.insert!(Ecto.Changeset.change(%Instance{}, attrs))
    end
  end

  defp apply_effect!(pilot_id, _mission, _next, %{kind: :fee, mode: :debit, credits: credits}) do
    {count, _} =
      Repo.update_all(
        from(a in PlayerAccount, where: a.id == ^pilot_id and a.credits >= ^credits),
        inc: [credits: -credits]
      )

    if count != 1, do: Repo.rollback(:insufficient_credits)
  end

  defp apply_effect!(_pilot_id, _mission, _next, %{kind: :fee, mode: :advance}), do: :ok

  defp apply_effect!(pilot_id, mission, next, %{kind: :reward} = reward) do
    details = %{
      "chapter" => mission.chapter,
      "revision" => mission.revision,
      "gross_credits" => reward.gross_credits,
      "advance_offset" => reward.advance_offset,
      "credited_credits" => reward.credited_credits,
      "funding" => Codec.encode(next).data["funding"]
    }

    receipt = %Reward{
      user_id: pilot_id,
      reward_id: reward.reward_id,
      credits: reward.credited_credits,
      details: details
    }

    case Repo.insert(receipt,
           on_conflict: :nothing,
           conflict_target: [:user_id, :reward_id],
           returning: true
         ) do
      {:ok, %Reward{id: id}} when is_integer(id) ->
        {count, _} =
          Repo.update_all(from(a in PlayerAccount, where: a.id == ^pilot_id),
            inc: [credits: reward.credited_credits]
          )

        if count != 1, do: Repo.rollback(:missing_account)

      {:ok, _} ->
        Repo.rollback(:inconsistent_reward_receipt)

      {:error, reason} ->
        Repo.rollback(reason)
    end
  end

  defp apply_effect!(_, _, _, _), do: Repo.rollback(:unsupported_effect)
end
