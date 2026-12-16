defmodule SpaceNova.RegionalResearchTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures
  alias Core.Industry.Anchor
  alias Core.Universe.SurfaceCoordinates
  alias SpaceNova.Research

  defp site(body) do
    {:ok, address} = SurfaceCoordinates.from_lat_lon(body, 10, 20)
    anchor = %Anchor{id: body <> "-bench", kind: :research_bench, address: address,
      radius_m: 4, height_tolerance_m: 2, revision: "test", commissioned: true, powered: true}
    {anchor, %{connected: true, ground_supported: true, revision: "test", position: address}}
  end

  test "regional foundation can only be acquired by a local staged trial" do
    pilot = player_account_fixture()
    id = "engineering.foundation"
    {earth, earth_facts} = site("earth")
    {mars, mars_facts} = site("mars")
    assert {:ok, :recorded} = Research.record_evidence(pilot.id, "earth.workshop_reference")
    assert {:error, :not_eligible} = Research.begin_research(pilot.id, id)
    assert {:error, :wrong_research_site} =
      Research.start_trial(pilot.id, id, mars, mars_facts, research_site: {"sol", "earth"})
    assert {:ok, :started} = Research.start_trial(pilot.id, id, earth, earth_facts)
    assert {:error, :not_in_progress} = Research.complete_research(pilot.id, id)
    assert {:ok, {:advanced, "prototype"}} =
      Research.record_trial_result(pilot.id, id, :sample_analyzed, "p1", earth, earth_facts)
    assert {:ok, {:advanced, "validation"}} =
      Research.record_trial_result(pilot.id, id, :prototype_built, "p2", earth, earth_facts)
    assert {:error, :wrong_research_site} =
      Research.record_trial_result(pilot.id, id, :prototype_validated, "p3", mars, mars_facts)
    assert {:ok, {:advanced, "acquired"}} =
      Research.record_trial_result(pilot.id, id, :prototype_validated, "p3", earth, earth_facts)
    assert Research.researched?(pilot.id, id)
  end

  test "hidden expansion research remains unknown without discovery" do
    pilot = player_account_fixture()
    {earth, facts} = site("earth")
    assert {:error, :unknown_technology} =
      Research.start_trial(pilot.id, "alpha_centauri.adaptive_biochemistry", earth, facts)
  end
end
