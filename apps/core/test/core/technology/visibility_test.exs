defmodule Core.Technology.VisibilityTest do
  use ExUnit.Case, async: true

  alias Core.Technology.{Definition, Knowledge, Visibility}

  defp technology(id, fields \\ []) do
    struct!(%Definition{id: id, discipline: :electronics}, fields)
  end

  defp knowledge(fields \\ []), do: Knowledge.new(fields)

  describe "knowledge assembly" do
    test "an empty model knows nothing rather than everything" do
      empty = knowledge()

      assert MapSet.size(empty.researched) == 0
      assert MapSet.size(empty.evidence) == 0
      assert empty.skills == %{}
      refute Visibility.eligible?(technology("x", required_facility: :research_bench), empty)
    end

    test "plain lists are accepted and a partly built model is normalized" do
      built = knowledge(researched: ["a"], evidence: ["e"], facilities: [:research_bench])

      assert MapSet.member?(built.researched, "a")
      assert MapSet.member?(built.facilities, :research_bench)

      bare = Knowledge.normalize(%Knowledge{})
      assert MapSet.size(bare.in_progress) == 0
      assert bare.skills == %{}
    end
  end

  describe "discovery" do
    test "an ordinary technology is never hidden from a pilot" do
      # A root with nothing to wait for is immediately eligible; one with unmet
      # prerequisites is an opportunity. Neither is ever undiscovered.
      assert Visibility.state(technology("basic"), knowledge()) == :eligible

      assert Visibility.state(
               technology("later", prerequisites: {:all_of, ["basic"]}),
               knowledge()
             ) == :opportunity
    end

    test "a hidden technology stays undiscovered until evidence is held" do
      hidden = technology("exotic", hidden: true, evidence: ["mineral_sample"])

      assert Visibility.state(hidden, knowledge()) == :undiscovered
      assert Visibility.state(hidden, knowledge(evidence: ["mineral_sample"])) == :eligible
    end

    test "one piece of evidence reveals the branch even when more is required" do
      hidden = technology("exotic", hidden: true, evidence: ["sample_a", "sample_b"])
      partial = knowledge(evidence: ["sample_a"])

      assert Visibility.discovered?(hidden, partial)
      refute Visibility.eligible?(hidden, partial)
      assert Visibility.state(hidden, partial) == :opportunity
    end
  end

  describe "states" do
    test "research in progress reads as in progress, not as eligible" do
      definition = technology("x")
      assert Visibility.state(definition, knowledge(in_progress: ["x"])) == :in_progress
    end

    test "a researched technology with no unlocks is researched, never manufacturable" do
      assert Visibility.state(technology("x"), knowledge(researched: ["x"])) == :researched
    end

    test "researching does not confer the ability to build" do
      definition = technology("x", unlocks: ["x_recipe"])

      assert Visibility.state(definition, knowledge(researched: ["x"])) == :researched

      assert Visibility.state(
               definition,
               knowledge(researched: ["x"], manufacturing: ["x_recipe"])
             ) == :manufacturable
    end

    test "manufacturing needs every unlock, not just one" do
      definition = technology("x", unlocks: ["recipe", "repair"])

      assert Visibility.state(
               definition,
               knowledge(researched: ["x"], manufacturing: ["recipe"])
             ) == :researched
    end

    test "prerequisites gate eligibility" do
      definition = technology("child", prerequisites: {:all_of, ["parent"]})

      assert Visibility.state(definition, knowledge()) == :opportunity
      assert Visibility.state(definition, knowledge(researched: ["parent"])) == :eligible
    end

    test "a required facility must actually be available" do
      definition = technology("x", required_facility: :physics_laboratory)

      assert Visibility.state(definition, knowledge()) == :opportunity

      assert Visibility.state(definition, knowledge(facilities: [:physics_laboratory])) ==
               :eligible

      assert Visibility.state(definition, knowledge(facilities: [:research_bench])) ==
               :opportunity
    end

    test "skill requirements are per discipline and never pooled" do
      definition = technology("x", required_skills: %{electronics: 3})

      assert Visibility.state(definition, knowledge(skills: %{electronics: 2})) == :opportunity
      assert Visibility.state(definition, knowledge(skills: %{electronics: 3})) == :eligible

      # Competency in another field is no substitute, however advanced.
      assert Visibility.state(definition, knowledge(skills: %{metallurgy: 10})) == :opportunity
    end

    test "an unknown discipline in a requirement can never be met" do
      definition = technology("x", required_skills: %{alchemy: 1})
      refute Visibility.eligible?(definition, knowledge(skills: %{alchemy: 10}))
    end
  end

  describe "retirement" do
    test "knowledge already acquired survives the catalog retiring a technology" do
      retired = technology("old", retired: true)
      assert Visibility.state(retired, knowledge(researched: ["old"])) == :researched
    end

    test "a tombstone is not something a pilot can work toward" do
      retired = technology("old", retired: true)

      assert Visibility.state(retired, knowledge()) == :undiscovered
      refute Visibility.eligible?(retired, knowledge())
      assert {:retired, "old"} in Visibility.blockers(retired, knowledge())
    end
  end

  describe "spoiler containment" do
    test "undiscovered technologies are dropped before anything reaches a client" do
      catalog = [
        technology("public"),
        technology("secret", hidden: true, evidence: ["deep_space_signal"]),
        technology("retired_secret", retired: true, hidden: true, evidence: ["old_signal"])
      ]

      visible = Visibility.visible(catalog, knowledge())

      assert Enum.map(visible, fn {definition, _state} -> definition.id end) == ["public"]
      refute Enum.any?(visible, fn {_definition, state} -> state == :undiscovered end)
    end

    test "evidence reveals exactly the branch it belongs to and nothing else" do
      catalog = [
        technology("secret_a", hidden: true, evidence: ["signal_a"]),
        technology("secret_b", hidden: true, evidence: ["signal_b"])
      ]

      visible = Visibility.visible(catalog, knowledge(evidence: ["signal_a"]))

      assert Enum.map(visible, fn {definition, _state} -> definition.id end) == ["secret_a"]
    end
  end

  describe "blockers" do
    test "report every unmet requirement so the interface can explain the lock" do
      definition =
        technology("reactor",
          prerequisites: {:all_of, ["alloys", "storage"]},
          evidence: ["prototype_validated"],
          required_facility: :physics_laboratory,
          required_skills: %{electronics: 4}
        )

      found = Visibility.blockers(definition, knowledge(researched: ["alloys"], skills: %{electronics: 1}))

      assert {:prerequisite, "storage"} in found
      refute {:prerequisite, "alloys"} in found
      assert {:evidence, "prototype_validated"} in found
      assert {:facility, :physics_laboratory} in found
      assert {:skill, :electronics, 4, 1} in found
    end

    test "are empty once the technology is eligible" do
      definition = technology("x", prerequisites: {:all_of, ["parent"]})
      assert Visibility.blockers(definition, knowledge(researched: ["parent"])) == []
    end
  end

  test "eligible/3 lists only what could be started right now" do
    catalog = [
      technology("ready"),
      technology("waiting", prerequisites: {:all_of, ["ready"]}),
      technology("done"),
      technology("hidden_one", hidden: true, evidence: ["unseen"])
    ]

    assert Enum.map(Visibility.eligible(catalog, knowledge(researched: ["done"])), & &1.id) ==
             ["ready"]
  end
end
