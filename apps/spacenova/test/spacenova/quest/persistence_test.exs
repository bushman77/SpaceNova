defmodule SpaceNova.Quest.PersistenceTest do
  use SpaceNova.DataCase

  import SpaceNova.AccountsFixtures
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.Quest.{Codec, Engine, Event, Instance, Loader, Persistence, Router, State}
  alias SpaceNova.Story.{Progress, Reward, Prologue}

  @root Path.expand("../../../priv/quests", __DIR__)
  @mission_path Path.join(@root, "campaign/sol/following_money/account_holder.exs")

  setup do
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, mission} = Loader.read_campaign(@mission_path, registry)
    assert {:ok, index} = Router.new([mission], registry)
    pilot = player_account_fixture()
    [tarek, sera] = mission.objectives

    %{mission: mission, index: index, pilot: pilot.id, tarek: tarek, sera: sera}
  end

  defp qualify(ctx, balance) do
    now = DateTime.utc_now()
    p = ctx.mission.prerequisite

    Repo.insert!(
      %Progress{
        user_id: ctx.pilot,
        chapter: Prologue.chapter(),
        step: 10,
        skipped: false,
        flags: %{},
        step_started_at: now,
        completed_at: now
      },
      on_conflict: :nothing,
      conflict_target: [:user_id, :chapter]
    )

    Repo.insert!(%Progress{
      user_id: ctx.pilot,
      chapter: p.chapter,
      step: 10,
      skipped: false,
      flags: Map.new(p.flags, &{&1, true}),
      step_started_at: now,
      completed_at: now
    })

    for {id, credits} <- Enum.zip(p.receipts, [200, 400, 600]) do
      Repo.insert!(%Reward{user_id: ctx.pilot, reward_id: id, credits: credits})
    end

    Repo.update!(Ecto.Changeset.change(Repo.get!(PlayerAccount, ctx.pilot), credits: balance))
    :ok
  end

  defp event(ctx, kind, contact, id) do
    %Event{
      id: id,
      kind: kind,
      pilot_id: ctx.pilot,
      mission_id: ctx.mission.id,
      revision: ctx.mission.revision,
      system_id: "sol",
      contact: contact
    }
  end

  defp record(ctx, kind, contact, id),
    do: Persistence.record(ctx.index, event(ctx, kind, contact, id))

  defp credits(ctx), do: Repo.get!(PlayerAccount, ctx.pilot).credits
  defp row(ctx), do: Repo.get_by(Instance, user_id: ctx.pilot, mission_id: ctx.mission.id)
  defp reward(ctx), do: Repo.get_by(Reward, user_id: ctx.pilot, reward_id: ctx.mission.id)

  defp accept(ctx) do
    assert {:ok, state, []} = record(ctx, :accept, ctx.mission.accept, "accept")
    assert state.status == :active
    state
  end

  defp objectives(ctx) do
    assert {:ok, _, []} = record(ctx, :dialogue, ctx.tarek.contact, "tarek")
    assert {:ok, state, [fee]} = record(ctx, :fee_confirmed, ctx.sera.contact, "sera")
    {state, fee}
  end

  test "missing prerequisites and read-only topics never create an instance", ctx do
    assert :ignored = record(ctx, :accept, ctx.mission.accept, "unqualified")
    assert :ok = qualify(ctx, 500)
    assert :ignored = record(ctx, :offer, ctx.mission.offer, "offer")
    assert :ignored = record(ctx, :fee_preview, ctx.sera.fee.preview, "preview")
    assert :ignored = record(ctx, :dialogue, ctx.tarek.contact, "premature")
    refute row(ctx)
    refute reward(ctx)
    assert credits(ctx) == 500
  end

  test "acceptance rechecks completed chapter flags and receipts in the database", ctx do
    qualify(ctx, 500)
    prior = Repo.get_by!(Progress, user_id: ctx.pilot, chapter: ctx.mission.prerequisite.chapter)
    skipped = Repo.update!(Ecto.Changeset.change(prior, skipped: true))
    assert :ignored = record(ctx, :accept, ctx.mission.accept, "skipped")
    missing_flags = Repo.update!(Ecto.Changeset.change(skipped, skipped: false, flags: %{}))
    assert :ignored = record(ctx, :accept, ctx.mission.accept, "flags")
    Repo.update!(Ecto.Changeset.change(missing_flags, flags: prior.flags))

    receipt =
      Repo.get_by!(Reward, user_id: ctx.pilot, reward_id: hd(ctx.mission.prerequisite.receipts))

    Repo.delete!(receipt)
    assert :ignored = record(ctx, :accept, ctx.mission.accept, "receipt")
    refute row(ctx)
  end

  test "paid mission persists evidence and receipts and never pays twice", ctx do
    qualify(ctx, 500)
    accepted = accept(ctx)
    assert {:ok, ^accepted} = Persistence.load(ctx.mission, ctx.pilot)
    assert :ignored = record(ctx, :accept, ctx.mission.accept, "repeat")
    assert :ignored = record(ctx, :turn_in, ctx.mission.turn_in, "early")
    assert :ignored = record(ctx, :fee_preview, ctx.sera.fee.preview, "preview")
    {state, fee} = objectives(ctx)
    assert fee.mode == :debit
    assert credits(ctx) == 460
    assert {:ok, ^state} = Persistence.load(ctx.mission, ctx.pilot)
    assert :ignored = record(ctx, :fee_confirmed, ctx.sera.contact, "sera")
    assert :ignored = record(ctx, :fee_confirmed, ctx.sera.contact, "sera-new-id")
    assert credits(ctx) == 460

    assert {:ok, complete, [intent]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert intent.credited_credits == 300
    assert complete.status == :completed
    assert {:ok, ^complete} = Persistence.load(ctx.mission, ctx.pilot)
    assert %Reward{credits: 300, details: details} = reward(ctx)
    assert details["gross_credits"] == 300
    assert details["advance_offset"] == 0
    assert details["funding"][ctx.sera.id]["mode"] == "debit"
    assert %Instance{status: "completed", completed_at: %DateTime{}} = row(ctx)
    assert :ignored = record(ctx, :turn_in, ctx.mission.turn_in, "finish-again")
    assert credits(ctx) == 760
  end

  test "successor unlocks only after the same pilot's committed predecessor and receipt", ctx do
    qualify(ctx, 500)

    requirement = %{
      mission_id: ctx.mission.id,
      chapter: ctx.mission.chapter,
      flags: Enum.map(ctx.mission.objectives, & &1.evidence),
      receipts: [ctx.mission.id]
    }

    # Synthetic successor tests the persistence seam without publishing
    # unfinished Mercury Ledger content or introducing a new station topic.
    second = %{
      ctx.mission
      | id: ctx.mission.chapter <> ".test_successor",
        prerequisite: requirement
    }

    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, index} = Router.new([ctx.mission, second], registry)
    successor = %{ctx | mission: second, index: index}

    eligible = fn ->
      Engine.eligible?(requirement, Persistence.prerequisite(second, ctx.pilot, index))
    end

    refute eligible.()
    assert :ignored = record(successor, :accept, second.accept, "early")
    accept(ctx)
    objectives(ctx)
    refute eligible.()
    assert :ignored = record(successor, :accept, second.accept, "not-turned-in")
    assert {:ok, _, [_]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert eligible.()

    other = %{successor | pilot: player_account_fixture().id}
    refute Engine.eligible?(requirement, Persistence.prerequisite(second, other.pilot, index))
    assert :ignored = record(other, :accept, second.accept, "other-pilot")

    receipt = reward(ctx)
    Repo.delete!(receipt)
    refute eligible.()
    assert :ignored = record(successor, :accept, second.accept, "missing-receipt")
    refute row(successor)

    Repo.insert!(%Reward{
      user_id: ctx.pilot,
      reward_id: receipt.reward_id,
      credits: receipt.credits,
      details: receipt.details
    })

    assert eligible.()

    assert {:ok, %State{status: :active}, []} =
             record(successor, :accept, second.accept, "eligible")

    assert :ignored = record(successor, :accept, second.accept, "repeat")
    assert credits(ctx) == 760
    assert reward(ctx).credits == 300
    assert {:ok, %State{status: :completed}} = Persistence.load(ctx.mission, ctx.pilot)
  end

  test "verified combat evidence persists once and requires separate hand-in for payment", ctx do
    qualify(ctx, 500)
    binding = %{script: "following_money_intercept"}

    objective = %{
      id: "resolve_transit",
      evidence: "transit_secured",
      requires: [],
      event: "combat_resolved",
      combat: binding,
      label: "Resolve Cinder-04"
    }

    mission = %{ctx.mission | id: ctx.mission.chapter <> ".test_combat",
                              objectives: [objective], reward_credits: 700}
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, index} = Router.new([mission], registry)
    combat_ctx = %{ctx | mission: mission, index: index}
    assert {:ok, _, []} = record(combat_ctx, :accept, mission.accept, "accept")
    assert :ignored = record(combat_ctx, :turn_in, mission.turn_in, "early")

    id = Core.Universe.StoryTraffic.intercept_id(ctx.pilot, :following_money_intercept, 7)
    verified = %{event(combat_ctx, :combat_resolved, binding, id) |
                 combat: %{voyage_number: 7, outcome: :surrender}}

    assert :ignored =
             Persistence.record(index, %{verified | combat: %{verified.combat | outcome: :retreat}})

    assert :ignored = Persistence.record(index, verified)

    armed_event = %{verified | kind: :combat_armed, combat: %{voyage_number: 7, outcome: :armed}}
    assert {:ok, armed, []} = Persistence.record(index, armed_event)
    assert {:ok, ^armed} = Persistence.load(mission, ctx.pilot)
    assert armed.attempts[objective.id].status == :armed
    assert :ignored = Persistence.record(index, armed_event)

    failure = %{verified | kind: :combat_failed, combat: %{voyage_number: 7, outcome: :defeat}}
    assert {:ok, failed, []} = Persistence.record(index, failure)
    assert {:ok, ^failed} = Persistence.load(mission, ctx.pilot)
    assert failed.evidence == MapSet.new()
    assert :ignored = Persistence.record(index, verified)
    assert :ignored = Persistence.record(index, armed_event)

    id = Core.Universe.StoryTraffic.intercept_id(ctx.pilot, :following_money_intercept, 8)
    verified = %{verified | id: id, combat: %{voyage_number: 8, outcome: :surrender}}
    armed_event = %{verified | kind: :combat_armed, combat: %{voyage_number: 8, outcome: :armed}}
    assert {:ok, armed, []} = Persistence.record(index, armed_event)
    assert {:ok, ^armed} = Persistence.load(mission, ctx.pilot)
    assert :ignored = Persistence.record(index, failure)

    assert {:ok, next, []} = Persistence.record(index, verified)
    assert next.status == :active
    assert next.attempts[objective.id].status == :resolved
    assert next.evidence == MapSet.new(["transit_secured"])

    saved = row(combat_ctx)
    corrupt = Map.delete(saved.data, "attempts")
    assert {:error, :invalid_saved_state} = Codec.decode(%{saved | data: corrupt}, mission)

    bad_id = put_in(saved.data, ["attempts", objective.id, "encounter_id"], "forged")
    assert {:error, :invalid_saved_state} = Codec.decode(%{saved | data: bad_id}, mission)
    assert {:ok, ^next} = Persistence.load(mission, ctx.pilot)
    assert :ignored = Persistence.record(index, verified)
    assert credits(ctx) == 500
    refute reward(combat_ctx)

    assert {:ok, %State{status: :completed}, [reward]} =
             record(combat_ctx, :turn_in, mission.turn_in, "finish")

    assert reward.credited_credits == 700
    assert credits(ctx) == 1200
    assert %Reward{credits: 700} = reward(combat_ctx)
    assert :ignored = record(combat_ctx, :turn_in, mission.turn_in, "again")
  end

  test "combat adapter stages only accepted qualifying voyages and reconciles lost attempts", ctx do
    qualify(ctx, 500)
    alias SpaceNova.Quest.Combat
    alias Core.Universe.{GreenStarbase, StoryTraffic}

    objective = %{
      id: "resolve_transit",
      evidence: "transit_secured",
      requires: [],
      event: "combat_resolved",
      combat: %{script: "following_money_intercept"},
      label: "Resolve Cinder-04"
    }

    mission = %{ctx.mission | id: ctx.mission.chapter <> ".test_adapter", objectives: [objective]}
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, index} = Router.new([mission], registry)
    catalog = %{missions: [mission], index: index, registry: registry}
    combat_ctx = %{ctx | mission: mission, index: index}

    nav = %{
      system_id: "sol", status: :traveling, origin_id: "mercury", destination_id: nil,
      destination_position_km: GreenStarbase.position_km(), free_flight: false,
      logout_paused: false, pending_encounter: nil, tactical_encounter: nil,
      travel_distance_km: 100.0, distance_travelled_km: 12.0, voyage_number: 7
    }

    stage = fn script, voyage ->
      id = StoryTraffic.intercept_id(ctx.pilot, script, voyage)
      send(self(), {:staged, id})
      {:ok, %{pending_encounter: %{id: id}}}
    end

    no_receipt = fn _ -> nil end
    assert :ignored = Combat.advance(catalog, ctx.pilot, nav, stage, no_receipt)
    refute_received {:staged, _}
    assert {:ok, _, []} = record(combat_ctx, :accept, mission.accept, "accept")
    assert :ignored = Combat.advance(catalog, ctx.pilot, %{nav | origin_id: "venus"}, stage, no_receipt)
    assert :staged = Combat.advance(catalog, ctx.pilot, nav, stage, no_receipt)
    assert_received {:staged, id}
    assert :ignored = Combat.advance(catalog, ctx.pilot, %{nav | pending_encounter: %{id: id}}, stage, no_receipt)
    refute_received {:staged, _}

    report = %{
      encounter_id: id,
      contact_id: StoryTraffic.contact_id(ctx.pilot, :following_money_intercept),
      voyage_number: 7
    }
    assert {:error, :quest_combat_report_mismatch} =
             Combat.settle(catalog, ctx.pilot, id, :victory, %{report | contact_id: "wrong"})

    assert {:ok, failed, []} = Combat.advance(catalog, ctx.pilot, nav, stage, no_receipt)
    assert failed.attempts[objective.id].status == :failed
    assert :ignored = Combat.settle(catalog, ctx.pilot, id, :victory, report)
    assert :ignored = Combat.advance(catalog, ctx.pilot, nav, stage, no_receipt)
    assert :staged = Combat.advance(catalog, ctx.pilot, %{nav | voyage_number: 8}, stage, no_receipt)
    assert_received {:staged, next_id}
    report = %{report | encounter_id: next_id, voyage_number: 8}
    assert {:ok, resolved, []} = Combat.settle(catalog, ctx.pilot, next_id, :surrender, report)
    assert resolved.evidence == MapSet.new(["transit_secured"])
    assert :ignored = Combat.settle(catalog, ctx.pilot, next_id, :surrender, report)
    assert credits(ctx) == 500
  end

  test "zero balance uses the full advance and settles 260 credits", ctx do
    qualify(ctx, 0)
    accept(ctx)
    {_state, fee} = objectives(ctx)
    assert fee.mode == :advance
    assert credits(ctx) == 0
    assert {:ok, _, [intent]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert intent.advance_offset == 40
    assert credits(ctx) == 260
    assert %Reward{credits: 260, details: %{"advance_offset" => 40}} = reward(ctx)
  end

  test "a balance of 39 is not partially debited", ctx do
    qualify(ctx, 39)
    accept(ctx)
    {_state, fee} = objectives(ctx)
    assert fee.mode == :advance
    assert credits(ctx) == 39
    assert {:ok, _, [_]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert credits(ctx) == 299
  end

  test "exactly 40 credits is debited and earns the gross reward", ctx do
    qualify(ctx, 40)
    accept(ctx)
    {_state, fee} = objectives(ctx)
    assert fee.mode == :debit
    assert credits(ctx) == 0
    assert {:ok, _, [_]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert credits(ctx) == 300
  end

  test "another pilot has independent progress and cannot inherit a paid objective", ctx do
    qualify(ctx, 500)
    accept(ctx)
    {state, _fee} = objectives(ctx)
    other = %{ctx | pilot: player_account_fixture().id}
    qualify(other, 500)
    assert :ignored = record(other, :turn_in, ctx.mission.turn_in, "finish")
    assert {:ok, %State{status: :available}} = Persistence.load(ctx.mission, other.pilot)
    refute row(other)
    assert {:ok, ^state} = Persistence.load(ctx.mission, ctx.pilot)
    assert credits(other) == 500
  end

  test "a preexisting inconsistent reward fails closed without modifying progress or credits",
       ctx do
    qualify(ctx, 500)
    accept(ctx)
    {state, _fee} = objectives(ctx)
    Repo.insert!(%Reward{user_id: ctx.pilot, reward_id: ctx.mission.id, credits: 300})

    assert {:error, :inconsistent_reward_receipt} =
             record(ctx, :turn_in, ctx.mission.turn_in, "finish")

    assert credits(ctx) == 460
    assert {:ok, ^state} = Persistence.load(ctx.mission, ctx.pilot)
  end

  test "rolling back an enclosing transaction rolls back quest progress and credits together",
       ctx do
    qualify(ctx, 500)
    accepted = accept(ctx)

    assert {:error, :forced_rollback} =
             Repo.transaction(fn ->
               objectives(ctx)
               assert credits(ctx) == 460
               assert {:ok, _, [_]} = record(ctx, :turn_in, ctx.mission.turn_in, "finish")
               assert credits(ctx) == 760
               Repo.rollback(:forced_rollback)
             end)

    assert credits(ctx) == 500
    refute reward(ctx)
    assert {:ok, ^accepted} = Persistence.load(ctx.mission, ctx.pilot)
  end

  test "forward revision survives available, active and completed state without a second reward",
       ctx do
    qualify(ctx, 500)
    revised = %{ctx.mission | revision: 2}
    assert {:ok, %State{revision: 2, status: :available}} = Persistence.load(revised, ctx.pilot)
    accept(ctx)
    {paid, _fee} = objectives(ctx)
    assert {:ok, upgraded} = Persistence.load(revised, ctx.pilot)
    assert upgraded == %{paid | revision: 2}
    assert row(ctx).revision == 1

    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, index} = Router.new([revised], registry)
    finish = %{event(ctx, :turn_in, ctx.mission.turn_in, "finish-v2") | revision: 2}
    assert {:ok, complete, [_]} = Persistence.record(index, finish)
    assert complete.revision == 2
    assert row(ctx).revision == 2
    assert credits(ctx) == 760
    assert {:ok, restored} = Persistence.load(%{revised | revision: 3}, ctx.pilot)
    assert restored == %{complete | revision: 3}
    assert credits(ctx) == 760
    assert :ignored = Persistence.record(index, finish)
  end

  test "incompatible saved objective facts produce a named logged revision error", ctx do
    qualify(ctx, 500)
    accept(ctx)
    {_state, _fee} = objectives(ctx)
    changed = %{ctx.tarek | evidence: "different_evidence"}
    revised = %{ctx.mission | revision: 2, objectives: [changed, ctx.sera]}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:error, :incompatible_quest_revision} = Persistence.load(revised, ctx.pilot)
      end)

    assert log =~ "Quest state cannot be restored"
    assert credits(ctx) == 460
    assert row(ctx).revision == 1
  end

  test "codec accepts additional consumed events while retaining minimum history", ctx do
    qualify(ctx, 500)
    accepted = accept(ctx)
    saved = row(ctx)
    data = Map.update!(saved.data, "processed", &["future-event" | &1])
    assert {:ok, restored} = Codec.decode(%{saved | data: data}, ctx.mission)
    assert restored.processed == MapSet.put(accepted.processed, "future-event")
  end

  test "codec rejects corrupt evidence and funding", ctx do
    qualify(ctx, 500)
    accept(ctx)
    {state, _fee} = objectives(ctx)
    saved = row(ctx)
    assert {:ok, ^state} = Codec.decode(saved, ctx.mission)
    assert {:ok, upgraded} = Codec.decode(saved, %{ctx.mission | revision: 2})
    assert upgraded == %{state | revision: 2}

    assert {:error, :invalid_saved_state} =
             Codec.decode(%{saved | data: Map.put(saved.data, "evidence", [])}, ctx.mission)

    assert {:error, :invalid_saved_state} =
             Codec.decode(%{saved | data: Map.put(saved.data, "funding", %{})}, ctx.mission)

    assert {:error, :invalid_saved_state} =
             Codec.decode(
               %{saved | data: Map.put(saved.data, "processed", ["accept"])},
               ctx.mission
             )
  end
end
