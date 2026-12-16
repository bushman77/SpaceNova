defmodule Core.Technology.RegionalCatalogTest do
  use ExUnit.Case, async: true
  alias Core.Technology.{Catalog, Knowledge, RegionalCatalog, Site, Visibility}
  alias Core.Universe.SurfaceCoordinates

  test "six distinct system branches form a valid graph with cross-system dependencies" do
    all = RegionalCatalog.all()
    assert :ok = Catalog.validate(all)
    assert MapSet.new(all, & &1.system) ==
      MapSet.new(~w(sol alpha_centauri barnard sirius epsilon_eridani tau_ceti))
    assert {:ok, countermeasure} = Catalog.fetch("tau_ceti.resonance_countermeasure", all)
    assert "epsilon_eridani.beacon_forensics" in Catalog.prerequisite_ids(countermeasure)
    assert "sirius.power_regulation" in Catalog.prerequisite_ids(countermeasure)
  end

  test "planet-local work requires the correct site but completed knowledge travels" do
    {:ok, node} = Catalog.fetch("sol.mars.dust_seals")
    held = Knowledge.new(researched: ["materials.structural_alloys"],
      evidence: ["mars.dust_abrasion_sample"], facilities: [:research_bench])
    assert :opportunity = Visibility.state(node, held, research_site: {"sol", "earth"})
    assert {:research_site, {"sol", "mars"}} in Visibility.blockers(node, held)
    assert :eligible = Visibility.state(node, held, research_site: {"sol", "mars"})
    known = Knowledge.new(researched: [node.id])
    assert :researched = Visibility.state(node, known, research_site: {"sol", "earth"})
  end

  test "unknown branches are not exposed and SOL coordinates cannot authorize expansion research" do
    {:ok, node} = Catalog.fetch("alpha_centauri.adaptive_biochemistry")
    assert :undiscovered = Visibility.state(node, Knowledge.new())
    assert Visibility.visible([node], Knowledge.new()) == []
    {:ok, earth} = SurfaceCoordinates.from_lat_lon("earth", 45, -110)
    assert {"sol", "earth"} = Site.from_address(earth)
    refute Site.matches?(node, Site.from_address(Map.put(earth, :system_id, "alpha_centauri")))
    assert {:error, problems} = Catalog.validate([%{node | research_site: {"bogus", nil},
      prerequisites: {:all_of, []}}])
    assert {:invalid_research_site, node.id} in problems
  end
end
