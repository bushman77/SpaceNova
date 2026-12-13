defmodule SpaceNova.Quest.DialogueTest do
  use ExUnit.Case, async: true

  alias Core.World.StationAttendants
  alias SpaceNova.Quest.{Dialogue, Engine, Event, Loader, State}

  @root Path.expand("../../../priv/quests", __DIR__)
  @mission_path Path.join(@root, "campaign/sol/following_money/account_holder.exs")
  @green "sol:starbase:green"
  @ship %{hull: 205, max_hull: 300, shields: 12, max_shields: 50}

  setup do
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, mission} = Loader.read_campaign(@mission_path, registry)
    assert {:ok, state} = State.new(mission, 42)

    facts = %{
      pilot_id: 42,
      credit_balance: 500,
      prerequisite: %{
        chapter: mission.prerequisite.chapter,
        complete: true,
        skipped: false,
        flags: Map.new(mission.prerequisite.flags, &{&1, true}),
        receipts: mission.prerequisite.receipts
      }
    }

    [tarek, sera] = mission.objectives
    %{mission: mission, registry: registry, state: state, facts: facts, tarek: tarek, sera: sera}
  end

  defp reply(station, npc) do
    contact = Enum.find(StationAttendants.public(station), &(&1.id == npc))
    pose = %{room_id: contact.room_id, x: contact.x, z: contact.z}
    assert {:ok, response} = StationAttendants.talk(station, pose, @ship, npc, "greeting")
    response
  end

  defp options(ctx, npc, previous \\ nil) do
    Dialogue.options(
      ctx.mission,
      ctx.state,
      ctx.registry,
      reply(@green, npc),
      ctx.facts,
      previous
    )
  end

  defp transition(ctx, kind, contact, id) do
    event = %Event{
      id: id,
      kind: kind,
      pilot_id: 42,
      mission_id: ctx.mission.id,
      revision: ctx.mission.revision,
      system_id: "sol",
      contact: contact
    }

    assert {:ok, state, _effects} = Engine.apply(ctx.mission, ctx.state, event, ctx.facts)
    %{ctx | state: state}
  end

  test "real station roster and exact NPC identities match the authored mission", ctx do
    assert [%{kind: :offer}] = options(ctx, "missions")
    assert [] = options(ctx, "trade")
    assert [] = options(ctx, "resupply")

    assert [] =
             Dialogue.options(
               ctx.mission,
               ctx.state,
               ctx.registry,
               reply("sol:base:mercury", "operations"),
               ctx.facts
             )
  end

  test "prerequisite and pilot isolation prevent premature offer visibility", ctx do
    assert [] = options(%{ctx | facts: %{ctx.facts | prerequisite: nil}}, "missions")
    assert [] = options(%{ctx | facts: %{ctx.facts | pilot_id: 43}}, "missions")
    assert [] = options(%{ctx | mission: %{ctx.mission | revision: 2}}, "missions")
  end

  test "explicit acceptance only appears after the exact offer context", ctx do
    assert [%{kind: :offer}] = options(ctx, "missions")
    assert [%{kind: :offer}] = options(ctx, "missions", {:offer, ctx.tarek.contact})

    assert [%{kind: :accept, id: id}] =
             options(ctx, "missions", {:offer, ctx.mission.offer})

    assert id == ctx.mission.accept.topic

    assert {:error, :invalid_station_topic} =
             Dialogue.resolve(
               ctx.mission,
               ctx.state,
               ctx.registry,
               reply(@green, "missions"),
               ctx.facts,
               nil,
               id
             )
  end

  test "accepted mission exposes parallel objectives but hides the hand-in", ctx do
    ctx = transition(ctx, :accept, ctx.mission.accept, "accept")
    assert [%{kind: :dialogue}] = options(ctx, "trade")
    assert [%{kind: :fee_preview}] = options(ctx, "resupply")
    assert [] = options(ctx, "missions")

    assert [%{kind: :fee_preview}] =
             options(ctx, "resupply", {:fee_preview, ctx.tarek.contact})

    assert [%{kind: :fee_confirmed}] =
             options(ctx, "resupply", {:fee_preview, ctx.sera.fee.preview})
  end

  test "fee and evidence reviews are read-only after completion; both unlock hand-in", ctx do
    ctx = transition(ctx, :accept, ctx.mission.accept, "accept")
    ctx = transition(ctx, :fee_confirmed, ctx.sera.contact, "sera")
    assert [%{kind: :review_fee}] = options(ctx, "resupply")
    assert [] = options(ctx, "missions")
    ctx = transition(ctx, :dialogue, ctx.tarek.contact, "tarek")
    assert [%{kind: :review}] = options(ctx, "trade")
    assert [%{kind: :turn_in}] = options(ctx, "missions")
    ctx = transition(ctx, :turn_in, ctx.mission.turn_in, "finish")
    assert [] = options(ctx, "missions")
    assert [%{kind: :review_fee}] = options(ctx, "resupply")
    assert [%{kind: :review}] = options(ctx, "trade")
  end

  test "dialogue resolves authored content only for an eligible exact contact and action", ctx do
    assert {:ok, %{kind: :offer, response: response}} =
             Dialogue.resolve(
               ctx.mission,
               ctx.state,
               ctx.registry,
               reply(@green, "missions"),
               ctx.facts,
               nil,
               ctx.mission.offer.topic
             )

    assert response =~ "clearing account"

    assert {:error, :invalid_station_topic} =
             Dialogue.resolve(
               ctx.mission,
               ctx.state,
               ctx.registry,
               reply(@green, "trade"),
               ctx.facts,
               nil,
               ctx.mission.offer.topic
             )

    mismatched = Map.put(reply(@green, "missions"), :station_id, "sol:base:mercury")
    assert [] = Dialogue.options(ctx.mission, ctx.state, ctx.registry, mismatched, ctx.facts)

    stale_name = Map.put(reply(@green, "missions"), :name, "Other NPC")
    assert [] = Dialogue.options(ctx.mission, ctx.state, ctx.registry, stale_name, ctx.facts)
  end
end
