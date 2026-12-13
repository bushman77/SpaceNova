defmodule SpaceNova.Quest.PresentationTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{Campaign, Loader, Presentation, State}

  @root Path.expand("../../../priv/quests", __DIR__)
  @mission Path.join(@root, "campaign/sol/following_money/account_holder.exs")

  test "presentation uses content and waits for every objective, including a third one" do
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, mission} = Loader.read_campaign(@mission, registry)
    [first, second] = mission.objectives

    third = %{
      id: "third",
      evidence: "third_evidence",
      requires: [],
      event: "dialogue",
      contact: %{station: "sol:base:mercury", npc: "operations", topic: "refinery"}
    }

    mission = %{
      mission
      | objectives: [first, second, third],
        presentation: %{
          mission.presentation
          | speaker: "New speaker",
            station: "New station",
            chapter_title: "New chapter"
        }
    }

    assert :ok = Campaign.validate(mission, registry)
    assert {:ok, state} = State.new(mission, 42)
    active = %{state | status: :active, completed: MapSet.new([first.id, second.id])}
    story = Presentation.story(mission, active, registry, nil)
    assert story.total_steps == 5
    assert story.step == 4
    assert story.prompt.speaker == "New speaker"
    assert story.prompt.station == "New station"
    assert story.prompt.objective == mission.presentation.active.objective
    assert Presentation.greeting(mission, active) == mission.presentation.active.text

    ready = %{active | completed: MapSet.put(active.completed, third.id)}
    assert Presentation.greeting(mission, ready) == mission.presentation.ready.text
    assert Presentation.story(mission, ready, registry, nil).step == 5
  end
end
