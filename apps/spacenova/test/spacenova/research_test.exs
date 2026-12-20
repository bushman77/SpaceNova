defmodule SpaceNova.ResearchTest do
  use SpaceNova.DataCase, async: true

  import SpaceNova.AccountsFixtures

  alias Core.Technology.Definition
  alias SpaceNova.Research
  alias SpaceNova.Research.{PlayerDiscovery, PlayerTechnology}
  alias SpaceNova.Skills

  setup do
    %{pilot: player_account_fixture()}
  end

  defp technology(id, fields \\ []) do
    struct!(%Definition{id: id, discipline: :electronics}, fields)
  end

  # A development catalog, passed explicitly. The shipped catalog is empty and
  # must stay that way until content is approved.
  defp catalog do
    [
      technology("basics"),
      technology("applied", prerequisites: {:all_of, ["basics"]}),
      technology("skilled", required_skills: %{electronics: 3}),
      technology("in_a_lab", required_facility: :physics_laboratory),
      technology("secret", hidden: true, evidence: ["deep_signal"]),
      technology("retired_line", retired: true)
    ]
  end

  describe "knowledge" do
    test "a new pilot knows nothing, and the world offers nothing yet", %{pilot: pilot} do
      held = Research.knowledge(pilot.id)

      assert MapSet.size(held.researched) == 0
      assert MapSet.size(held.in_progress) == 0
      assert MapSet.size(held.evidence) == 0
      assert held.skills == %{}
      # No facility can be built and no production system exists.
      assert MapSet.size(held.facilities) == 0
      assert MapSet.size(held.manufacturing) == 0
    end

    test "separates research in progress from research acquired", %{pilot: pilot} do
      assert {:ok, 3} = Skills.set_competency(pilot.id, :electronics, 3)
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert {:ok, :started} = Research.begin_research(pilot.id, "skilled", catalog: catalog())
      assert {:ok, :researched} = Research.complete_research(pilot.id, "basics")

      held = Research.knowledge(pilot.id)

      assert MapSet.member?(held.researched, "basics")
      assert MapSet.member?(held.in_progress, "skilled")
      refute MapSet.member?(held.researched, "skilled")
      refute MapSet.member?(held.in_progress, "basics")
    end

    test "carries the pilot's per-discipline competency", %{pilot: pilot} do
      assert {:ok, 3} = Skills.set_competency(pilot.id, :electronics, 3)
      assert Research.knowledge(pilot.id).skills == %{electronics: 3}
    end

    test "belongs to one pilot", %{pilot: pilot} do
      other = player_account_fixture()
      assert {:ok, :recorded} = Research.record_evidence(pilot.id, "deep_signal")

      assert MapSet.size(Research.knowledge(other.id).evidence) == 0
    end
  end

  describe "evidence" do
    test "is recorded once and recording it again is not an error", %{pilot: pilot} do
      assert {:ok, :recorded} = Research.record_evidence(pilot.id, "mineral_sample", "survey")
      assert {:ok, :already_held} = Research.record_evidence(pilot.id, "mineral_sample", "survey")
      assert {:ok, :already_held} = Research.record_evidence(pilot.id, "mineral_sample")

      assert Repo.aggregate(PlayerDiscovery, :count) == 1
      assert MapSet.member?(Research.knowledge(pilot.id).evidence, "mineral_sample")
    end

    test "refuses a blank or malformed identifier", %{pilot: pilot} do
      assert Research.record_evidence(pilot.id, "") == {:error, :invalid_evidence}
      assert Research.record_evidence(pilot.id, "   ") == {:error, :invalid_evidence}
      assert Research.record_evidence(pilot.id, :atom) == {:error, :invalid_evidence}
      assert Repo.aggregate(PlayerDiscovery, :count) == 0
    end
  end

  describe "beginning research" do
    test "succeeds when every requirement is met", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert Repo.aggregate(PlayerTechnology, :count) == 1
    end

    test "starting twice is not an error and does not add a second row", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())

      assert {:ok, :already_started} =
               Research.begin_research(pilot.id, "basics", catalog: catalog())

      assert Repo.aggregate(PlayerTechnology, :count) == 1
    end

    test "refuses a technology with unmet prerequisites", %{pilot: pilot} do
      assert Research.begin_research(pilot.id, "applied", catalog: catalog()) ==
               {:error, :not_eligible}

      assert Repo.aggregate(PlayerTechnology, :count) == 0
    end

    test "accepts it once the prerequisite is actually researched", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert {:ok, :researched} = Research.complete_research(pilot.id, "basics")

      assert {:ok, :started} = Research.begin_research(pilot.id, "applied", catalog: catalog())
    end

    test "refuses when per-discipline competency is short", %{pilot: pilot} do
      assert {:ok, 2} = Skills.set_competency(pilot.id, :electronics, 2)

      assert Research.begin_research(pilot.id, "skilled", catalog: catalog()) ==
               {:error, :not_eligible}

      assert {:ok, 3} = Skills.set_competency(pilot.id, :electronics, 3)
      assert {:ok, :started} = Research.begin_research(pilot.id, "skilled", catalog: catalog())
    end

    test "competency in another discipline is no substitute", %{pilot: pilot} do
      assert {:ok, 10} = Skills.set_competency(pilot.id, :metallurgy, 10)

      assert Research.begin_research(pilot.id, "skilled", catalog: catalog()) ==
               {:error, :not_eligible}
    end

    test "refuses research needing a facility, because none can be built yet", %{pilot: pilot} do
      assert Research.begin_research(pilot.id, "in_a_lab", catalog: catalog()) ==
               {:error, :not_eligible}
    end

    test "refuses a technology that does not exist", %{pilot: pilot} do
      assert Research.begin_research(pilot.id, "no_such_thing", catalog: catalog()) ==
               {:error, :unknown_technology}
    end

    test "reports a hidden undiscovered technology as unknown, not as ineligible",
         %{pilot: pilot} do
      # A probe must not be able to tell "does not exist" from "exists but is
      # hidden from you", or the graph leaks through its own error messages.
      assert Research.begin_research(pilot.id, "secret", catalog: catalog()) ==
               {:error, :unknown_technology}

      assert {:ok, :recorded} = Research.record_evidence(pilot.id, "deep_signal")
      assert {:ok, :started} = Research.begin_research(pilot.id, "secret", catalog: catalog())
    end

    test "refuses a retired technology", %{pilot: pilot} do
      assert Research.begin_research(pilot.id, "retired_line", catalog: catalog()) ==
               {:error, :unknown_technology}
    end

    test "refuses a malformed request", %{pilot: pilot} do
      assert Research.begin_research(pilot.id, :basics, catalog: catalog()) ==
               {:error, :invalid_request}

      assert Research.begin_research(0, "basics", catalog: catalog()) == {:error, :invalid_request}
    end
  end

  describe "completing research" do
    test "advances research that is in progress", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert {:ok, :researched} = Research.complete_research(pilot.id, "basics")

      assert Research.researched?(pilot.id, "basics")
    end

    test "completing twice is not an error and grants nothing further", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert {:ok, :researched} = Research.complete_research(pilot.id, "basics")
      assert {:ok, :already_researched} = Research.complete_research(pilot.id, "basics")

      assert Repo.aggregate(PlayerTechnology, :count) == 1
    end

    test "refuses to complete research that was never started", %{pilot: pilot} do
      assert Research.complete_research(pilot.id, "basics") == {:error, :not_in_progress}
      refute Research.researched?(pilot.id, "basics")
      assert Repo.aggregate(PlayerTechnology, :count) == 0
    end

    test "a stray completion cannot award a technology to the wrong pilot", %{pilot: pilot} do
      other = player_account_fixture()
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())

      assert Research.complete_research(other.id, "basics") == {:error, :not_in_progress}
      refute Research.researched?(other.id, "basics")
    end

    test "beginning research again after completing it reports it as acquired", %{pilot: pilot} do
      assert {:ok, :started} = Research.begin_research(pilot.id, "basics", catalog: catalog())
      assert {:ok, :researched} = Research.complete_research(pilot.id, "basics")

      assert {:ok, :already_researched} =
               Research.begin_research(pilot.id, "basics", catalog: catalog())
    end
  end

  test "nothing in the context can revoke acquired knowledge" do
    # Section 19: a catalog change must never silently take knowledge back. The
    # absence of these functions is what enforces it.
    refute function_exported?(Research, :revoke, 2)
    refute function_exported?(Research, :delete_research, 2)
    refute function_exported?(Research, :reset_research, 1)
  end

  test "owning equipment cannot confer research", %{pilot: pilot} do
    # Section 5: receiving an item never transfers the knowledge behind it.
    # There is no path from inventory into this context at all.
    assert {:ok, _} = SpaceNova.Inventory.create_default_equipment_for_account(pilot.id)
    assert {:ok, _} = SpaceNova.Inventory.add_equipment(pilot.id, "lf4", 5)

    assert MapSet.size(Research.knowledge(pilot.id).researched) == 0
    refute Research.researched?(pilot.id, "basics")
  end
end
