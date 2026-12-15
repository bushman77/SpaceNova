defmodule SpaceNova.StagedResearchTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures
  alias Core.Industry.Anchor
  alias Core.Technology.Definition
  alias Core.Universe.SurfaceCoordinates
  alias SpaceNova.Research

  test "research needs discovery, active facility and ordered unique experimental proofs" do
    pilot = player_account_fixture()
    {:ok, address} = SurfaceCoordinates.from_lat_lon("earth", 45, -110)
    anchor = %Anchor{id: "bench", kind: :research_bench, address: address,
      radius_m: 4, height_tolerance_m: 2, revision: "test", commissioned: true, powered: true}
    facts = %{connected: true, ground_supported: true, revision: "test", position: address}
    catalog = [%Definition{id: "drive", discipline: :aerospace_engineering,
      required_facility: :research_bench, hidden: true, evidence: ["plate"]}]
    opts = [catalog: catalog]

    assert {:error, :unknown_technology} = Research.start_trial(pilot.id, "drive", anchor, facts, opts)
    assert {:ok, :recorded} = Research.record_evidence(pilot.id, "plate", "hull")
    assert {:ok, :started} = Research.start_trial(pilot.id, "drive", anchor, facts, opts)
    assert {:error, :not_in_progress} = Research.complete_research(pilot.id, "drive")
    assert {:error, :unexpected_result} =
      Research.record_trial_result(pilot.id, "drive", :prototype_validated, "proof-1", anchor, facts, opts)
    assert {:ok, {:advanced, "prototype"}} =
      Research.record_trial_result(pilot.id, "drive", :sample_analyzed, "proof-1", anchor, facts, opts)
    assert {:ok, {:already_recorded, "prototype"}} =
      Research.record_trial_result(pilot.id, "drive", :sample_analyzed, "proof-1", anchor, facts, opts)
    assert {:error, :proof_reused} =
      Research.record_trial_result(pilot.id, "drive", :prototype_built, "proof-1", anchor, facts, opts)
    assert {:ok, {:advanced, "validation"}} =
      Research.record_trial_result(pilot.id, "drive", :prototype_built, "proof-2", anchor, facts, opts)
    refute Research.researched?(pilot.id, "drive")
    assert {:error, :facility_unavailable} =
      Research.record_trial_result(pilot.id, "drive", :prototype_validated, "proof-3", anchor,
        %{facts | connected: false}, opts)
    assert {:ok, {:advanced, "acquired"}} =
      Research.record_trial_result(pilot.id, "drive", :prototype_validated, "proof-3", anchor, facts, opts)
    assert Research.researched?(pilot.id, "drive")
  end
end
