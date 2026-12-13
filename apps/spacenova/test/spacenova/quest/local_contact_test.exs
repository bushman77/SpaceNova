defmodule SpaceNova.Quest.LocalContactTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{LocalContact, Presentation, State}
  alias SpaceNova.Story.LeakedRoutes

  @station "sol:remote:venus"
  @npc "venus_auditor"
  @topic "quest.test.remote"

  setup do
    contact = %{station: @station, npc: @npc, topic: @topic}

    objective = %{
      id: "confirm",
      evidence: "confirmed",
      requires: [],
      event: "dialogue",
      contact: contact
    }

    prompt = %{text: "Investigate", objective: "Investigate"}
    mission = %{
      id: "sol.test.remote",
      chapter: "sol.test",
      revision: 1,
      title: "Test remote assignment",
      objectives: [objective],
      turn_in: %{station: "sol:base:mercury", npc: "operations", topic: "quest.test.finish"},
      presentation: %{
        chapter_title: "Test",
        speaker: "Juno",
        station: "Green Starbase",
        available: prompt,
        active: prompt,
        ready: prompt,
        completed: prompt
      }
    }

    registry = %{
      {@station, @npc} => %{
        name: "Nadia Pell",
        topics: [%{id: @topic, label: "Confirm account", response: "Confirmed"}]
      }
    }

    {:ok, state} = State.new(mission, 42)
    %{mission: mission, state: state, registry: registry, facts: %{pilot_id: 42}}
  end

  test "only an active, outstanding and dependency-ready remote objective is offered", ctx do
    refute LocalContact.offer(ctx.mission, ctx.state, ctx.registry, ctx.facts)
    active = %{ctx.state | status: :active}
    assert %{npc_id: @npc, topic: @topic, location_id: "venus", mission_id: id} =
             LocalContact.offer(ctx.mission, active, ctx.registry, ctx.facts)

    assert id == ctx.mission.id
    refute LocalContact.offer(ctx.mission, active, ctx.registry, %{pilot_id: 43})

    [objective] = ctx.mission.objectives
    waiting = %{ctx.mission | objectives: [%{objective | requires: ["earlier"]}]}
    refute LocalContact.offer(waiting, active, ctx.registry, ctx.facts)

    done = %{active | completed: MapSet.new(["confirm"])}
    refute LocalContact.offer(ctx.mission, done, ctx.registry, ctx.facts)
    refute LocalContact.offer(ctx.mission, %{done | status: :completed}, ctx.registry, ctx.facts)
  end

  test "HUD reuses the existing local communications action only while outstanding", ctx do
    active = %{ctx.state | status: :active}
    assert %{prompt: %{action: %{id: "contact_story", label: "Contact Nadia Pell"}}} =
             Presentation.story(ctx.mission, active, ctx.registry, nil)

    done = %{active | completed: MapSet.new(["confirm"])}
    assert %{prompt: %{action: nil}} =
             Presentation.story(ctx.mission, done, ctx.registry, nil)
  end

  test "remote directory cannot impersonate a station attendant or another character" do
    assert LocalContact.known?(@station, @npc, "Nadia Pell")
    refute LocalContact.known?(@station, @npc, "Another person")
    refute LocalContact.known?("sol:base:venus", @npc, "Nadia Pell")
  end

  test "existing navigation gate rejects wrong location, travel, combat and free flight", ctx do
    active = %{ctx.state | status: :active}
    contact = LocalContact.offer(ctx.mission, active, ctx.registry, ctx.facts)

    nav = %{
      system_id: "sol",
      status: :idle,
      location_id: "venus",
      pending_encounter: nil,
      tactical_encounter: nil,
      free_flight: false,
      logout_paused: false
    }

    assert LeakedRoutes.local_contact_available?(contact, nav)

    for change <- [
          %{location_id: "earth"},
          %{system_id: "other"},
          %{status: :traveling},
          %{pending_encounter: %{id: "pending"}},
          %{tactical_encounter: %{id: "active"}},
          %{free_flight: true},
          %{logout_paused: true}
        ] do
      refute LeakedRoutes.local_contact_available?(contact, Map.merge(nav, change))
    end
  end
end
