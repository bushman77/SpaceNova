defmodule SpaceNova.Quest.CombatObjectiveTest do
  use ExUnit.Case, async: true

  alias Core.Universe.StoryTraffic
  alias SpaceNova.Quest.{Campaign, Dialogue, Engine, Event, Loader, Presentation, Router, State}

  @root Path.expand("../../../priv/quests", __DIR__)
  @script :following_money_intercept
  @binding %{script: "following_money_intercept"}
  @pilot 42
  @voyage 7

  setup do
    assert {:ok, registry} = Loader.load(@root)
    path = Path.join(@root, "campaign/sol/following_money/account_holder.exs")
    assert {:ok, original} = Loader.read_campaign(path, registry)

    [first, _] = original.objectives
    combat = %{
      id: "resolve_transit",
      evidence: "transit_secured",
      requires: [first.id],
      event: "combat_resolved",
      combat: @binding,
      label: "Resolve Cinder-04 interception"
    }

    mission = %{original | id: original.chapter <> ".test_combat", objectives: [first, combat]}
    {:ok, state} = State.new(mission, @pilot)

    active = %{
      state
      | status: :active,
        completed: MapSet.new([first.id]),
        evidence: MapSet.new([first.evidence]),
        processed: MapSet.new(["accept", "first"])
    }

    event = %Event{
      id: StoryTraffic.intercept_id(@pilot, @script, @voyage),
      kind: :combat_resolved,
      pilot_id: @pilot,
      mission_id: mission.id,
      revision: mission.revision,
      system_id: "sol",
      contact: @binding,
      combat: %{voyage_number: @voyage, outcome: :victory}
    }

    %{mission: mission, registry: registry, state: state, active: active, combat: combat, event: event}
  end

  test "authored combat objective is validated and routed without an NPC topic", ctx do
    assert :ok = Campaign.validate(ctx.mission, ctx.registry)
    assert {:ok, index} = Router.new([ctx.mission], ctx.registry)
    assert map_size(index) == 6
    assert {:ok, ctx.mission, ctx.active} ==
             Router.route(index, ctx.event, %{State.key(ctx.active) => ctx.active})

    [first, combat] = ctx.mission.objectives
    bad = %{combat | combat: %{script: "unknown"}}
    assert {:error, :invalid_objective} =
             Campaign.validate(%{ctx.mission | objectives: [first, bad]}, ctx.registry)

    duplicate = %{combat | id: "another", evidence: "another"}
    assert {:error, :duplicate_combat_binding} =
             Campaign.validate(%{ctx.mission | objectives: [first, combat, duplicate]}, ctx.registry)

    path = Path.join(System.tmp_dir!(), "combat-quest-#{System.unique_integer([:positive])}.exs")
    on_exit(fn -> File.rm(path) end)
    File.write!(path, inspect(ctx.mission, limit: :infinity, printable_limit: :infinity))
    assert {:ok, ctx.mission} == Loader.read_campaign(path, ctx.registry)
  end

  defp arm(ctx, state, event) do
    armed = %{event | kind: :combat_armed, combat: %{event.combat | outcome: :armed}}
    assert {:ok, next, []} = Engine.apply(ctx.mission, state, armed)
    next
  end

  test "victory or surrender records evidence once without a reward", ctx do
    for outcome <- [:victory, :surrender] do
      event = %{ctx.event | combat: %{ctx.event.combat | outcome: outcome}}
      assert Event.valid?(event)
      assert :ignored = Engine.apply(ctx.mission, ctx.active, event)
      armed = arm(ctx, ctx.active, event)
      assert {:ok, next, []} = Engine.apply(ctx.mission, armed, event)
      assert next.status == :active
      assert MapSet.member?(next.evidence, "transit_secured")
      assert MapSet.member?(next.processed, event.id)
      assert Engine.ready_to_settle?(ctx.mission, next)
      assert :ignored = Engine.apply(ctx.mission, next, event)

      retry = %{event | id: StoryTraffic.intercept_id(@pilot, @script, @voyage + 1),
                        combat: %{event.combat | voyage_number: @voyage + 1}}
      assert :ignored = Engine.apply(ctx.mission, next, retry)
    end
  end

  test "wrong ownership, script, voyage, unsuccessful outcome and premature combat cannot advance", ctx do
    e = ctx.event
    assert :ignored = Engine.apply(ctx.mission, ctx.state, e)
    assert :ignored = Engine.apply(ctx.mission, %{ctx.active | completed: MapSet.new()}, e)

    active = arm(ctx, ctx.active, e)

    for bad <- [
          %{e | pilot_id: 43},
          %{e | mission_id: "another"},
          %{e | revision: 2},
          %{e | system_id: "other"},
          %{e | id: "forged"},
          %{e | combat: %{e.combat | voyage_number: 8}},
          %{e | combat: nil},
          %{e | contact: %{script: "leaked_routes_intercept"}},
          %{e | combat: %{e.combat | outcome: :retreat}},
          %{e | combat: %{e.combat | outcome: :defeat}},
          %{e | combat: %{e.combat | outcome: :escaped}}
        ] do
      assert :ignored = Engine.apply(ctx.mission, active, bad)
    end

    station = %{active | scope: {:station, "sol:base:mercury"}}
    assert :ignored = Engine.apply(ctx.mission, station, e)
  end

  test "failed attempts close permanently and only a newer authorized voyage may retry", ctx do
    event = ctx.event
    armed = arm(ctx, ctx.active, event)
    arm_event = %{event | kind: :combat_armed, combat: %{event.combat | outcome: :armed}}
    assert :ignored = Engine.apply(ctx.mission, armed, arm_event)

    newer = %{event | id: StoryTraffic.intercept_id(@pilot, @script, @voyage + 1),
                      combat: %{event.combat | voyage_number: @voyage + 1}}
    next_arm = %{newer | kind: :combat_armed, combat: %{newer.combat | outcome: :armed}}
    assert :ignored = Engine.apply(ctx.mission, armed, next_arm)
    assert :ignored = Engine.apply(ctx.mission, armed, newer)

    for outcome <- [:defeat, :retreat, :escaped, :ignored, :cancelled, :encounter_lost] do
      failure = %{event | kind: :combat_failed, combat: %{event.combat | outcome: outcome}}
      assert {:ok, failed, []} = Engine.apply(ctx.mission, armed, failure)
      assert failed.evidence == ctx.active.evidence
      assert failed.processed == ctx.active.processed
      assert failed.attempts[ctx.combat.id].status == :failed
      assert :ignored = Engine.apply(ctx.mission, failed, event)
      assert :ignored = Engine.apply(ctx.mission, failed, arm_event)
      assert :ignored = Engine.apply(ctx.mission, failed, failure)

      retried = arm(ctx, failed, newer)
      assert :ignored = Engine.apply(ctx.mission, retried, event)
      assert :ignored = Engine.apply(ctx.mission, retried, failure)
      assert {:ok, resolved, []} = Engine.apply(ctx.mission, retried, newer)
      assert resolved.attempts[ctx.combat.id].status == :resolved
      assert MapSet.member?(resolved.evidence, "transit_secured")
    end
  end

  test "HUD shows combat check but station dialogue cannot expose or settle it", ctx do
    story = Presentation.story(ctx.mission, ctx.active, ctx.registry, nil)
    assert [_, %{done: false, label: "Resolve Cinder-04 interception"}] = story.prompt.checks

    contact = ctx.mission.turn_in
    {:ok, npc} = SpaceNova.Quest.Registry.fetch(ctx.registry, contact.station, contact.npc)
    reply = %{station_id: contact.station, attendant_id: contact.npc, name: npc.name}

    assert Dialogue.options(ctx.mission, ctx.active, ctx.registry, reply, %{pilot_id: @pilot}) == []

    assert {:ok, next, []} = Engine.apply(ctx.mission, arm(ctx, ctx.active, ctx.event), ctx.event)
    assert [_, %{done: true}] = Presentation.story(ctx.mission, next, ctx.registry, nil).prompt.checks
    assert [%{kind: :turn_in}] =
             Dialogue.options(ctx.mission, next, ctx.registry, reply, %{pilot_id: @pilot})
  end
end
