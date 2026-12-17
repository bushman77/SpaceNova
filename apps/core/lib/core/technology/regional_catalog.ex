defmodule Core.Technology.RegionalCatalog do
  @moduledoc """
  First commissioned design catalogue for SOL and the first five expansion
  systems. Foundation engineering and basic masonry have starter portable
  bench interactions; other entries remain server-side research content,
  not commissioned labs, recipes, flight clearances or newly playable worlds.
  Basic personal salvage crafting is deliberately outside this graph.
  """
  alias Core.Technology.Definition

  def all do
    [
      node("engineering.foundation", :mechanical_engineering, "sol", "earth",
        :research_bench, [], ["earth.workshop_reference"], false),
      %{node("construction.basic_masonry", :construction, "sol", "earth",
        :research_bench, ["engineering.foundation"], ["earth.granite_sample"], false) |
        unlocks: ["granite_foundation", "granite_wall", "granite_doorway"]},
      node("materials.structural_alloys", :metallurgy, "sol", "earth",
        :metallurgical_laboratory, ["engineering.foundation"], ["earth.alloy_sample"], false),
      node("energy.storage", :energy_systems, "sol", "earth",
        :research_bench, ["engineering.foundation"], ["earth.cell_discharge_data"], false),
      node("electronics.precision", :electronics, "sol", "earth",
        :research_bench, ["engineering.foundation"], ["earth.circuit_reference"], false),
      node("environment.life_support", :environmental_science, "sol", "earth",
        :chemical_laboratory, ["engineering.foundation"], ["earth.life_support_reference"], false),
      node("sol.earth.drive_restoration", :aerospace_engineering, "sol", "earth",
        :research_bench, ["engineering.foundation","materials.structural_alloys","energy.storage"], ["drive_specification_plate"], true),
      node("sol.mars.dust_seals", :mechanical_engineering, "sol", "mars",
        :research_bench, ["materials.structural_alloys"], ["mars.dust_abrasion_sample"], true),
      node("sol.mars.closed_loop_habitat", :environmental_science, "sol", "mars",
        :chemical_laboratory, ["sol.mars.dust_seals","environment.life_support"], ["mars.habitat_trial_data"], true),
      node("sol.venus.corrosion_barriers", :chemistry, "sol", "venus",
        :chemical_laboratory, ["materials.structural_alloys"], ["venus.corrosion_sample"], true),
      node("sol.venus.active_thermal_control", :environmental_science, "sol", "venus",
        :experimental_test_facility, ["sol.venus.corrosion_barriers","energy.storage"], ["venus.thermal_cycle_data"], true),
      node("sol.mercury.thermal_alloys", :metallurgy, "sol", "mercury",
        :metallurgical_laboratory, ["materials.structural_alloys"], ["mercury.thermal_alloy_sample"], true),
      node("sol.mercury.solar_conversion", :energy_systems, "sol", "mercury",
        :experimental_test_facility, ["sol.mercury.thermal_alloys","electronics.precision","energy.storage"], ["mercury.solar_flux_data"], true),
      node("sol.passage_calibration", :navigation, "sol", nil,
        :physics_laboratory, ["electronics.precision","sol.mercury.solar_conversion","sol.venus.active_thermal_control"], ["sol.authenticated_passage_calibration"], true),
      node("passage_transit", :aerospace_engineering, "sol", nil,
        :aerospace_laboratory, ["sol.passage_calibration","sol.mars.closed_loop_habitat"], ["sol.passage_approach_trial"], true),
      node("alpha_centauri.adaptive_biochemistry", :biotechnology, "alpha_centauri", nil,
        :biological_laboratory, ["environment.life_support"], ["alpha_centauri.bioassay"], true),
      node("alpha_centauri.stabilizer_diagnostics", :electronics, "alpha_centauri", nil,
        :experimental_test_facility, ["passage_transit","electronics.precision"], ["alpha_centauri.stabilizer_telemetry"], true),
      node("barnard.cryogenic_materials", :metallurgy, "barnard", nil,
        :metallurgical_laboratory, ["materials.structural_alloys"], ["barnard.cryogenic_fracture_data"], true),
      node("barnard.convoy_reconstruction", :aerospace_engineering, "barnard", nil,
        :aerospace_laboratory, ["barnard.cryogenic_materials","alpha_centauri.stabilizer_diagnostics"], ["barnard.convoy_blackbox"], true),
      node("sirius.high_density_storage", :energy_systems, "sirius", nil,
        :physics_laboratory, ["energy.storage","sol.mercury.thermal_alloys"], ["sirius.storage_cell_analysis"], true),
      node("sirius.power_regulation", :electronics, "sirius", nil,
        :experimental_test_facility, ["sirius.high_density_storage","barnard.cryogenic_materials"], ["sirius.regulator_load_data"], true),
      node("epsilon_eridani.remote_industrial_control", :electronics, "epsilon_eridani", nil,
        :experimental_test_facility, ["sirius.power_regulation","sol.mars.dust_seals"], ["epsilon_eridani.controller_audit"], true),
      node("epsilon_eridani.beacon_forensics", :xenoscience, "epsilon_eridani", nil,
        :physics_laboratory, ["epsilon_eridani.remote_industrial_control","alpha_centauri.stabilizer_diagnostics"], ["epsilon_eridani.independent_beacon_trace"], true),
      node("tau_ceti.field_resistant_composites", :metallurgy, "tau_ceti", nil,
        :metallurgical_laboratory, ["barnard.cryogenic_materials","sol.mercury.thermal_alloys"], ["tau_ceti.composite_field_data"], true),
      node("tau_ceti.resonance_countermeasure", :xenoscience, "tau_ceti", nil,
        :containment_laboratory, ["tau_ceti.field_resistant_composites","epsilon_eridani.beacon_forensics","sirius.power_regulation"], ["tau_ceti.authenticated_experiment_record"], true)
    ]
  end

  defp node(id, discipline, system, body, facility, prerequisites, evidence, hidden) do
    %Definition{
      id: id,
      discipline: discipline,
      system: system,
      research_site: {system, body},
      required_facility: facility,
      prerequisites: {:all_of, prerequisites},
      evidence: evidence,
      hidden: hidden
    }
  end
end
