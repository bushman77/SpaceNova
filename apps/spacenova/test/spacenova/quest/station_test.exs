defmodule SpaceNova.Quest.StationTest do
  use SpaceNova.DataCase

  import SpaceNova.AccountsFixtures
  alias Core.World.StationAttendants
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.Quest.{Catalog, Combat, LocalContact, Persistence, State, Station}
  alias Core.Universe.{GreenStarbase, StoryTraffic}
  alias SpaceNova.Story.{Progress, Prologue, Reward}

  @green "sol:starbase:green"
  @ship %{hull: 205, max_hull: 300, shields: 12, max_shields: 50}
  @session 1001

  setup do
    catalog = Catalog.snapshot()
    pilot = player_account_fixture()
    mission = Enum.find(catalog.missions, &(&1.id == "sol.following_money.account_holder"))
    [tarek, sera] = mission.objectives
    %{catalog: catalog, mission: mission, pilot: pilot.id, tarek: tarek, sera: sera}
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
  end

  defp reply(contact) do
    npc = Enum.find(StationAttendants.public(contact.station), &(&1.id == contact.npc))
    pose = %{room_id: npc.room_id, x: npc.x, z: npc.z}

    assert {:ok, response} =
             StationAttendants.talk(contact.station, pose, @ship, npc.id, "greeting")

    response
  end

  defp talk(ctx, contact, previous \\ nil) do
    Station.handle(ctx.catalog, @session, ctx.pilot, reply(contact), contact.topic, previous)
  end

  defp credits(ctx), do: Repo.get!(PlayerAccount, ctx.pilot).credits
  defp state(ctx), do: Persistence.load(ctx.mission, ctx.pilot)
  defp reward(ctx), do: Repo.get_by(Reward, user_id: ctx.pilot, reward_id: ctx.mission.id)

  defp accept(ctx) do
    assert {:ok, offer, context} = talk(ctx, ctx.mission.offer)
    assert offer.quest.status == :available
    assert [%{id: id}] = offer.topics
    assert id == ctx.mission.accept.topic
    assert {:ok, %State{status: :available}} = state(ctx)
    assert {:ok, response, nil} = talk(ctx, ctx.mission.accept, context)
    assert response.quest.status == :active
    assert response.story.mission_id == ctx.mission.id
    assert response.story.step == 2
  end

  test "supervised catalog has reviewed mission and real NPC identities", ctx do
    assert ctx.mission.id == "sol.following_money.account_holder"
    assert ctx.catalog.topics[ctx.mission.offer.topic] == ctx.mission
    assert map_size(ctx.catalog.registry) == 5
    assert map_size(ctx.catalog.index) == 12
    assert length(ctx.catalog.missions) == 3
  end

  test "unqualified pilot cannot open the offer", ctx do
    assert {:error, :invalid_station_topic} = talk(ctx, ctx.mission.offer)
    assert {:ok, %State{status: :available}} = state(ctx)
    refute reward(ctx)
  end

  test "acceptance requires matching unexpired session-bound offer context", ctx do
    qualify(ctx, 500)
    assert {:error, :quest_offer_required} = talk(ctx, ctx.mission.accept)
    assert {:ok, _response, context} = talk(ctx, ctx.mission.offer)

    for wrong <- [
          %{context | session_id: @session + 1},
          %{context | pilot_id: ctx.pilot + 1},
          %{context | revision: 2},
          %{context | contact: ctx.tarek.contact}
        ] do
      assert {:error, :quest_offer_required} = talk(ctx, ctx.mission.accept, wrong)
    end

    assert (context.expires_at - System.monotonic_time(:second)) in 295..300

    expired = %{context | expires_at: System.monotonic_time(:second) - 1}
    assert {:error, :quest_offer_expired} = talk(ctx, ctx.mission.accept, expired)
    assert {:ok, %State{status: :available}} = state(ctx)
    assert {:ok, %{quest: %{status: :active}}, nil} = talk(ctx, ctx.mission.accept, context)
    assert {:error, :invalid_station_topic} = talk(ctx, ctx.mission.accept, context)
  end

  test "full paid conversation sequence settles once and preserves ordinary topics", ctx do
    qualify(ctx, 500)
    accept(ctx)
    assert {:error, :invalid_station_topic} = talk(ctx, ctx.mission.turn_in)
    assert {:ok, _, nil} = talk(ctx, ctx.tarek.contact)
    assert {:error, :quest_fee_preview_required} = talk(ctx, ctx.sera.contact)
    assert {:ok, preview, context} = talk(ctx, ctx.sera.fee.preview)
    assert preview.message =~ "Forty credits"
    assert credits(ctx) == 500

    assert {:error, :quest_fee_preview_required} =
             talk(ctx, ctx.sera.contact, %{context | session_id: 999})

    expired = %{context | expires_at: System.monotonic_time(:second) - 1}
    assert {:error, :quest_fee_preview_expired} = talk(ctx, ctx.sera.contact, expired)
    assert credits(ctx) == 500

    assert {:ok, paid, nil} = talk(ctx, ctx.sera.contact, context)
    assert paid.message =~ "Access fee paid: 40 credits."
    assert credits(ctx) == 460
    assert Enum.any?(paid.topics, &(&1.id == ctx.sera.contact.topic))
    assert {:ok, review, nil} = talk(ctx, ctx.sera.contact)
    refute review.message =~ "Access fee paid"
    assert credits(ctx) == 460

    assert {:ok, complete, nil} = talk(ctx, ctx.mission.turn_in)
    assert complete.quest.status == :completed
    assert complete.story.mission_id == "sol.following_money.mercury_ledger"
    assert complete.story.complete == false
    assert complete.story.step == 1
    assert complete.message =~ "credited: 300"
    assert %Reward{credits: 300} = reward(ctx)
    assert {:error, :invalid_station_topic} = talk(ctx, ctx.mission.turn_in)
    assert credits(ctx) == 760
  end

  test "advance conversation does not debit an insufficient balance", ctx do
    qualify(ctx, 39)
    accept(ctx)
    assert {:ok, _, context} = talk(ctx, ctx.sera.fee.preview)
    assert {:ok, paid, nil} = talk(ctx, ctx.sera.contact, context)
    assert paid.message =~ "Helios advanced 40"
    assert credits(ctx) == 39
    assert {:ok, _, nil} = talk(ctx, ctx.tarek.contact)
    assert {:ok, complete, nil} = talk(ctx, ctx.mission.turn_in)
    assert complete.message =~ "advance offset: 40; credited: 260"
    assert %Reward{credits: 260} = reward(ctx)
    assert credits(ctx) == 299
  end

  test "greeting appends only eligible public topics when enabled", ctx do
    previous = Application.get_env(:spacenova, :scripted_quests_enabled)
    on_exit(fn -> Application.put_env(:spacenova, :scripted_quests_enabled, previous) end)

    greeting = reply(ctx.mission.offer)
    Application.put_env(:spacenova, :scripted_quests_enabled, false)
    assert Station.attach_topics(greeting, ctx.pilot) == greeting
    Application.put_env(:spacenova, :scripted_quests_enabled, true)
    assert Station.attach_topics(greeting, ctx.pilot) == greeting
    qualify(ctx, 500)
    response = Station.attach_topics(greeting, ctx.pilot)
    assert Enum.take(response.topics, length(greeting.topics)) == greeting.topics
    assert [%{id: topic, label: _}] = response.topics -- greeting.topics
    assert topic == ctx.mission.offer.topic
    assert {:ok, %State{status: :available}} = state(ctx)
  end

  test "scripted HUD and Juno greeting follow durable mission state and actual receipt", ctx do
    previous = Application.get_env(:spacenova, :scripted_quests_enabled)
    Application.put_env(:spacenova, :scripted_quests_enabled, true)
    on_exit(fn -> Application.put_env(:spacenova, :scripted_quests_enabled, previous) end)

    assert Station.story_snapshot(ctx.pilot) == nil
    qualify(ctx, 39)

    assert %{
             chapter: "sol.following_money",
             step: 1,
             total_steps: 4,
             complete: false,
             can_skip: false,
             reward: nil
           } = Station.story_snapshot(ctx.pilot)

    greeting = reply(ctx.mission.offer)

    assert Station.attach_topics(greeting, ctx.pilot, "greeting").message =~
             "lead on the clearing account"

    accept(ctx)

    assert %{step: 2, prompt: %{checks: [%{done: false}, %{done: false}]}} =
             Station.story_snapshot(ctx.pilot)

    assert {:ok, _, nil} = talk(ctx, ctx.tarek.contact)

    assert %{step: 3, prompt: %{checks: [%{done: true}, %{done: false}]}} =
             Station.story_snapshot(ctx.pilot)

    assert {:ok, _, context} = talk(ctx, ctx.sera.fee.preview)
    assert {:ok, _, nil} = talk(ctx, ctx.sera.contact, context)

    assert %{step: 4, complete: false, prompt: %{objective: objective}} =
             Station.story_snapshot(ctx.pilot)

    assert objective =~ "Return to Juno"

    assert {:ok, _, nil} = talk(ctx, ctx.mission.turn_in)

    assert %{mission_id: "sol.following_money.mercury_ledger", step: 1, complete: false,
             prompt: %{action: nil}} = Station.story_snapshot(ctx.pilot)
    assert %Reward{credits: 260} = reward(ctx)

    final = Station.attach_topics(greeting, ctx.pilot, "contracts")
    assert final.message =~ "Mercury ledger"
    assert Enum.any?(final.topics, &(&1.id == "following_money.offer_mercury_ledger"))
    refute Enum.any?(final.topics, &(&1.id == ctx.mission.offer.topic))
    assert credits(ctx) == 299
    Application.put_env(:spacenova, :scripted_quests_enabled, false)
    assert Station.story_snapshot(ctx.pilot) == nil
  end

  test "complete chapter requires paid predecessors, Venus, Mercury, authorized combat and Juno", ctx do
    previous = Application.get_env(:spacenova, :scripted_quests_enabled)
    Application.put_env(:spacenova, :scripted_quests_enabled, true)
    on_exit(fn -> Application.put_env(:spacenova, :scripted_quests_enabled, previous) end)

    ledger = Enum.find(ctx.catalog.missions, &(&1.id == "sol.following_money.mercury_ledger"))
    [nadia, orin] = ledger.objectives
    chain = Enum.find(ctx.catalog.missions, &(&1.id == "sol.following_money.chain_of_custody"))
    [transit, delivery] = chain.objectives

    qualify(ctx, 500)
    assert {:error, :invalid_station_topic} = talk(ctx, chain.offer)
    assert {:error, :invalid_station_topic} = talk(ctx, ledger.offer)
    accept(ctx)
    assert {:ok, _, nil} = talk(ctx, ctx.tarek.contact)
    assert {:ok, _, fee_context} = talk(ctx, ctx.sera.fee.preview)
    assert {:ok, _, nil} = talk(ctx, ctx.sera.contact, fee_context)
    assert {:ok, _, nil} = talk(ctx, ctx.mission.turn_in)
    assert credits(ctx) == 760

    assert {:ok, _, offer_context} = talk(ctx, ledger.offer)
    refute Station.local_contact(ctx.pilot)
    assert {:ok, response, nil} = talk(ctx, ledger.accept, offer_context)
    assert response.story.prompt.action.id == "contact_story"
    assert {:error, :invalid_station_topic} = talk(ctx, orin.contact)
    assert credits(ctx) == 760

    assert %{topic: topic} = contact = Station.local_contact(ctx.pilot)
    assert topic == nadia.contact.topic
    assert {:error, :local_story_contact_required} =
             Station.local_talk(@session, ctx.pilot, %{contact | npc_id: "wrong"})

    assert {:ok, %{story: %{prompt: %{action: nil, objective: objective}}}} =
             Station.local_talk(@session, ctx.pilot, contact)
    assert objective =~ "Mercurial Forward Base"
    assert {:ok, %State{status: :active, evidence: evidence}} =
             Persistence.load(ledger, ctx.pilot)
    assert evidence == MapSet.new(["account_confirmed"])
    assert {:error, :local_story_contact_required} = Station.local_talk(@session, ctx.pilot, contact)
    refute Station.local_contact(ctx.pilot)

    {:ok, entry} = LocalContact.lookup(nadia.contact.station, nadia.contact.npc)
    wrong = LocalContact.reply(nadia.contact, entry)
    assert {:error, :invalid_station_topic} =
             Station.handle(ctx.catalog, @session, ctx.pilot, wrong, orin.contact.topic, nil)

    assert {:ok, complete, nil} = talk(ctx, orin.contact)
    assert complete.quest.status == :completed
    assert complete.story.mission_id == chain.id
    refute complete.story.complete
    assert complete.story.step == 1
    assert credits(ctx) == 1260
    assert {:ok, %State{status: :completed, evidence: evidence, processed: processed}} =
             Persistence.load(ledger, ctx.pilot)
    assert evidence == MapSet.new(["account_confirmed", "refinery_access_log"])
    assert MapSet.size(processed) == 3
    assert %Reward{credits: 500} = Persistence.reward_receipt(ledger, ctx.pilot)

    assert {:ok, review, nil} = talk(ctx, orin.contact)
    refute review.message =~ "Assignment complete."
    assert credits(ctx) == 1260

    assert {:error, :quest_offer_required} = talk(ctx, chain.accept)
    assert {:ok, _, context} = talk(ctx, chain.offer)
    # Opening and closing the offer does not accept or arm the mission.
    assert {:ok, %State{status: :available, attempts: %{}}} =
             Persistence.load(chain, ctx.pilot)
    assert {:ok, _, context2} = talk(ctx, chain.offer)
    assert {:error, :quest_offer_required} =
             talk(ctx, chain.accept, %{context | session_id: @session + 1})
    assert {:ok, accepted, nil} = talk(ctx, chain.accept, context2)
    assert accepted.story.mission_id == chain.id
    assert accepted.story.step == 2
    assert {:error, :invalid_station_topic} = talk(ctx, chain.turn_in)

    nav = %{
      system_id: "sol", status: :traveling, origin_id: "mercury",
      destination_id: nil, destination_position_km: GreenStarbase.position_km(),
      free_flight: false, logout_paused: false, pending_encounter: nil,
      tactical_encounter: nil, travel_distance_km: 100.0,
      distance_travelled_km: 12.0, voyage_number: 7
    }

    stage = fn script, voyage ->
      id = StoryTraffic.intercept_id(ctx.pilot, script, voyage)
      {:ok, %{pending_encounter: %{id: id}}}
    end
    receipt = fn _ -> nil end
    assert :ignored = Combat.advance(ctx.catalog, ctx.pilot, %{nav | origin_id: "venus"}, stage, receipt)
    assert :staged = Combat.advance(ctx.catalog, ctx.pilot, nav, stage, receipt)
    id = StoryTraffic.intercept_id(ctx.pilot, :following_money_intercept, 7)
    report = %{encounter_id: id, voyage_number: 7,
               contact_id: StoryTraffic.contact_id(ctx.pilot, :following_money_intercept)}

    assert {:ok, failed, []} = Combat.settle(ctx.catalog, ctx.pilot, id, :retreat, report)
    assert failed.attempts[transit.id].status == :failed
    assert {:error, :invalid_station_topic} = talk(ctx, chain.turn_in)
    assert :ignored = Combat.advance(ctx.catalog, ctx.pilot, nav, stage, receipt)
    assert :staged = Combat.advance(ctx.catalog, ctx.pilot, %{nav | voyage_number: 8}, stage, receipt)
    next_id = StoryTraffic.intercept_id(ctx.pilot, :following_money_intercept, 8)
    assert :ignored = Combat.settle(ctx.catalog, ctx.pilot, id, :victory, report)
    assert {:ok, secured, []} =
             Combat.settle(ctx.catalog, ctx.pilot, next_id, :victory,
               %{report | encounter_id: next_id, voyage_number: 8})

    assert secured.evidence == MapSet.new(["transit_secured"])
    assert %{mission_id: mission_id, step: 3, complete: false} = Station.story_snapshot(ctx.pilot)
    assert mission_id == chain.id
    assert credits(ctx) == 1260

    assert {:ok, complete, nil} = talk(ctx, delivery.contact)
    assert complete.quest.status == :completed
    assert complete.story.complete
    assert complete.story.reward.credits == 700
    assert complete.story.prompt.objective =~ "Following the Money complete"
    assert {:ok, %State{status: :completed, evidence: evidence}} =
             Persistence.load(chain, ctx.pilot)
    assert evidence == MapSet.new(["transit_secured", "ledger_delivered"])
    assert %Reward{credits: 700} = Persistence.reward_receipt(chain, ctx.pilot)
    assert credits(ctx) == 1960

    assert {:ok, review, nil} = talk(ctx, delivery.contact)
    refute review.message =~ "Assignment complete."
    assert credits(ctx) == 1960
  end

  test "wrong station or contact cannot obtain evidence", ctx do
    qualify(ctx, 500)
    accept(ctx)
    wrong = reply(%{station: @green, npc: "missions"})

    assert {:error, :invalid_station_topic} =
             Station.handle(ctx.catalog, @session, ctx.pilot, wrong, ctx.tarek.contact.topic, nil)

    mercury = reply(%{station: "sol:base:mercury", npc: "operations"})

    assert {:error, :invalid_station_topic} =
             Station.handle(
               ctx.catalog,
               @session,
               ctx.pilot,
               mercury,
               ctx.tarek.contact.topic,
               nil
             )

    assert {:ok, state} = state(ctx)
    assert MapSet.size(state.completed) == 0
    assert credits(ctx) == 500
  end
end
