defmodule SpaceNova.Story.GroundsideTest do
  use ExUnit.Case, async: true
  alias SpaceNova.Story.Groundside

  defp event(type, attrs \\ %{}), do: Map.merge(%{pilot_id: 1, type: type}, attrs)

  defp next(progress, type, attrs \\ %{}) do
    {:ok, updated, _effects} = Groundside.apply(progress, event(type, attrs))
    updated
  end

  test "only explicitly marked new pilots enter a commissioned Groundside" do
    assert Groundside.entry_path(%{}) == :legacy
    assert Groundside.entry_path(%{prologue_exists: true, new_pilot_cohort: true,
      groundside_enabled: true, commissioned: true}) == :legacy
    assert Groundside.entry_path(%{new_pilot_cohort: true, groundside_enabled: true,
      commissioned: false}) == :legacy
    assert Groundside.entry_path(%{new_pilot_cohort: true, groundside_enabled: true,
      commissioned: true}) == :groundside
    assert Groundside.entry_path(%{new_pilot_cohort: true, groundside_started: true}) ==
      :groundside_recovery
    assert Groundside.entry_path(%{groundside_complete: true}) == :first_run
  end

  test "ordered verified events lead to orbit, not flight control input" do
    initial = Groundside.new(1)
    assert :ignore = Groundside.apply(initial, event(:yard_reached, %{commissioned: true}))
    assert :ignore = Groundside.apply(initial, %{type: :accept_take_the_hull, pilot_id: 2})

    progress =
      initial
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})

    assert progress.step == 6
    assert :ignore = Groundside.apply(progress, event(:yard_signoff, %{hull_id: "hull", verified: true}))
    assert {:ok, fabricated, [{:receipt, "sol.groundside:first_fabrication"}]} =
      Groundside.apply(progress, event(:drive_fabricated, %{settled: true, component_id: "part"}))
    assert :ignore = Groundside.apply(fabricated, event(:drive_fabricated, %{settled: true, component_id: "part"}))

    fitted = next(fabricated, :drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})

    assert {:ok, signed, [{:release_hull_and_berth, "hull", "sol.groundside:airworthy"}]} =
      Groundside.apply(fitted, event(:yard_signoff, %{hull_id: "hull", verified: true}))

    assert signed.step == 7
    assert :ignore = Groundside.apply(signed, event(:flight_controls))
    assert :ignore = Groundside.apply(signed, event(:orbital_flight_confirmed,
      %{hull_id: "wrong", airworthy_receipt: true, owns_hull: true, in_orbit: true}))

    completed = next(signed, :orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: true})
    assert completed.step == Groundside.complete_step()
    assert :ignore = Groundside.apply(completed, event(:pause))
  end

  test "step 2 requires crafting-aware tools_crafted event, not equipment_drawn" do
    initial = Groundside.new(1)
    accepted = next(initial, :accept_take_the_hull)
    reached = next(accepted, :yard_reached, %{commissioned: true})

    assert reached.step == 2
    assert :ignore = Groundside.apply(reached, event(:equipment_drawn, %{suit_equipped: true, cutter_held: true}))
    assert :ignore = Groundside.apply(reached, event(:tools_crafted, %{pack_crafted: true, cutter_crafted: false}))
    assert :ignore = Groundside.apply(reached, event(:tools_crafted, %{pack_crafted: false, cutter_crafted: true}))

    crafted = next(reached, :tools_crafted, %{pack_crafted: true, cutter_crafted: true})
    assert crafted.flags["tools_crafted"] == true
  end

  test "pause does not complete or bypass the chapter" do
    progress = Groundside.new(1) |> next(:pause)
    assert progress.skipped
    assert :ignore = Groundside.apply(progress, event(:accept_take_the_hull))
    resumed = next(progress, :resume)
    assert resumed.step == 1
    refute resumed.skipped
  end

  test "wants?/2 returns correct values per step" do
    initial = Groundside.new(1)
    assert Groundside.wants?(initial, :accept)
    assert not Groundside.wants?(initial, :tools_crafted)

    reached = next(initial, :accept_take_the_hull) |> next(:yard_reached, %{commissioned: true})
    assert Groundside.wants?(reached, :tools_crafted)
    assert Groundside.wants?(reached, :drive_surveyed)
    assert not Groundside.wants?(reached, :accept)

    assert not Groundside.wants?(nil, :accept)
    assert not Groundside.wants?(%{skipped: true}, :accept)
    assert not Groundside.wants?(Groundside.new(1) |> next(:pause) |> next(:resume), :flight_controls)
  end

  test "wants?/2 is false at complete step" do
    completed = Groundside.new(1)
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})
      |> next(:drive_fabricated, %{settled: true, component_id: "part"})
      |> next(:drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})
      |> next(:yard_signoff, %{hull_id: "hull", verified: true})
      |> next(:orbital_flight_confirmed,
        %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: true})

    assert completed.step == Groundside.complete_step()
    assert not Groundside.wants?(completed, :accept)
    assert not Groundside.wants?(completed, :tools_crafted)
  end

  test "prompt/1 returns a map with speaker, station, text, objective for each step" do
    initial = Groundside.new(1)
    p1 = Groundside.prompt(initial)
    assert p1.speaker == "Dispatcher Halden Ross"
    assert is_binary(p1.text)
    assert is_binary(p1.objective)

    reached = next(initial, :accept_take_the_hull) |> next(:yard_reached, %{commissioned: true})
    p2 = Groundside.prompt(reached)
    assert is_binary(p2.text)
    assert is_binary(p2.objective)
    assert is_list(p2.checks)

    completed = Groundside.prompt(%{step: Groundside.complete_step(), flags: %{}, skipped: false})
    assert is_binary(completed.objective)
  end

  test "topics/2 returns acceptance topics at the right steps" do
    initial = Groundside.new(1)
    assert [%{id: "groundside.accept_take_the_hull"}] = Groundside.topics(initial, "return_shuttle")

    accepted = next(initial, :accept_take_the_hull)
    assert [] = Groundside.topics(accepted, "return_shuttle")

    reached = next(accepted, :yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})

    assert [%{id: "groundside.accept_source_the_alloy"}] = Groundside.topics(reached, "return_shuttle")

    assert [] = Groundside.topics(initial, "yard_supervisor")
    assert [] = Groundside.topics(nil, "return_shuttle")
    assert [] = Groundside.topics(%{skipped: true}, "return_shuttle")
  end

  test "public/1 returns the correct HUD state" do
    initial = Groundside.new(1)
    pub = Groundside.public(initial)
    assert pub.chapter == "sol.groundside"
    assert pub.step == 1
    assert pub.total_steps == 7
    refute pub.complete
    refute pub.license
    assert is_map(pub.prompt)
    assert is_nil(pub.reward)
  end

  test "public/1 shows complete state with rewards" do
    completed = %{step: Groundside.complete_step(), flags: %{}, skipped: false}
    pub = Groundside.public(completed)
    assert pub.complete
    assert pub.reward.airworthy == "sol.groundside:airworthy"
    assert pub.reward.fabrication == "sol.groundside:first_fabrication"
  end

  test "public/1 returns nil prompt when skipped" do
    skipped = %{step: 1, flags: %{}, skipped: true}
    pub = Groundside.public(skipped)
    assert is_nil(pub.prompt)
  end

  test "scene/2 returns scenes for step transitions" do
    from_1 = %{step: 1, flags: %{}, skipped: false}
    to_2 = %{step: 2, flags: %{}, skipped: false}
    scene = Groundside.scene(from_1, to_2)
    assert scene.id == "groundside:yard_reached"
    assert is_list(scene.lines)
    assert length(scene.lines) == 1

    from_6 = %{step: 6, flags: %{}, skipped: false}
    to_7 = %{step: 7, flags: %{}, skipped: false}
    scene = Groundside.scene(from_6, to_7)
    assert scene.id == "groundside:signed_off"

    from_7 = %{step: 7, flags: %{}, skipped: false}
    to_complete = %{step: Groundside.complete_step(), flags: %{}, skipped: false}
    scene = Groundside.scene(from_7, to_complete)
    assert scene.id == "groundside:complete"
  end

  test "scene/2 returns nil for no transition or skipped" do
    same = %{step: 1, flags: %{}, skipped: false}
    assert is_nil(Groundside.scene(same, same))

    skipped = %{step: 1, flags: %{}, skipped: true}
    to_2 = %{step: 2, flags: %{}, skipped: true}
    assert is_nil(Groundside.scene(skipped, to_2))
  end

  test "out-of-order and wrong-pilot events are ignored" do
    initial = Groundside.new(1)

    assert :ignore = Groundside.apply(initial, event(:tools_crafted, %{pack_crafted: true, cutter_crafted: true}))
    assert :ignore = Groundside.apply(initial, event(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true}))

    accepted = next(initial, :accept_take_the_hull)
    assert :ignore = Groundside.apply(accepted, event(:tools_crafted, %{pack_crafted: true, cutter_crafted: true}))
    assert :ignore = Groundside.apply(accepted, event(:accept_source_the_alloy))

    wrong_pilot = Groundside.apply(initial, %{type: :accept_take_the_hull, pilot_id: 999})
    assert :ignore = wrong_pilot
  end

  test "drive_fabricated is idempotent and drive_fitted requires matching component_id" do
    progress =
      Groundside.new(1)
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})

    assert {:ok, fabricated, [{:receipt, "sol.groundside:first_fabrication"}]} =
      Groundside.apply(progress, event(:drive_fabricated, %{settled: true, component_id: "part"}))

    assert :ignore = Groundside.apply(fabricated, event(:drive_fabricated, %{settled: true, component_id: "part"}))
    assert :ignore = Groundside.apply(fabricated, event(:drive_fabricated, %{settled: true, component_id: "other"}))

    assert :ignore = Groundside.apply(fabricated, event(:drive_fitted, %{component_id: "wrong", hull_id: "hull", verified: true}))

    fitted = next(fabricated, :drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})
    assert fitted.flags["fitted"] == true
    assert fitted.flags["hull_id"] == "hull"
  end

  test "yard_signoff requires fitted hull and matching hull_id" do
    progress =
      Groundside.new(1)
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})
      |> next(:drive_fabricated, %{settled: true, component_id: "part"})
      |> next(:drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})

    assert :ignore = Groundside.apply(progress, event(:yard_signoff, %{hull_id: "wrong", verified: true}))
    assert :ignore = Groundside.apply(progress, event(:yard_signoff, %{hull_id: "hull", verified: false}))

    assert {:ok, signed, [{:release_hull_and_berth, "hull", "sol.groundside:airworthy"}]} =
      Groundside.apply(progress, event(:yard_signoff, %{hull_id: "hull", verified: true}))
    assert signed.step == 7
  end

  test "orbital_flight_confirmed requires all fields matching" do
    progress =
      Groundside.new(1)
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})
      |> next(:drive_fabricated, %{settled: true, component_id: "part"})
      |> next(:drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})
      |> next(:yard_signoff, %{hull_id: "hull", verified: true})

    assert :ignore = Groundside.apply(progress, event(:orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: false, owns_hull: true, in_orbit: true}))
    assert :ignore = Groundside.apply(progress, event(:orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: false, in_orbit: true}))
    assert :ignore = Groundside.apply(progress, event(:orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: false}))

    completed = next(progress, :orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: true})
    assert completed.step == Groundside.complete_step()
  end

  test "wants?/2 accepts orbital_flight_confirmed only at step 7" do
    initial = Groundside.new(1)
    assert not Groundside.wants?(initial, :orbital_flight_confirmed)

    accepted = next(initial, :accept_take_the_hull)
    assert not Groundside.wants?(accepted, :orbital_flight_confirmed)

    reached = next(accepted, :yard_reached, %{commissioned: true})
    assert not Groundside.wants?(reached, :orbital_flight_confirmed)

    surveyed =
      next(reached, :tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
    assert not Groundside.wants?(surveyed, :orbital_flight_confirmed)

    refined =
      next(surveyed, :accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
    assert not Groundside.wants?(refined, :orbital_flight_confirmed)

    fitted =
      next(refined, :accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})
      |> next(:drive_fabricated, %{settled: true, component_id: "part"})
      |> next(:drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})
    assert not Groundside.wants?(fitted, :orbital_flight_confirmed)

    signed = next(fitted, :yard_signoff, %{hull_id: "hull", verified: true})
    assert signed.step == 7
    assert Groundside.wants?(signed, :orbital_flight_confirmed)
  end

  test "unverified orbital flight cannot complete the quest, verified does" do
    signed =
      Groundside.new(1)
      |> next(:accept_take_the_hull)
      |> next(:yard_reached, %{commissioned: true})
      |> next(:tools_crafted, %{pack_crafted: true, cutter_crafted: true})
      |> next(:drive_surveyed, %{evidence_id: "drive_specification_plate", persisted: true})
      |> next(:accept_source_the_alloy)
      |> next(:seam_reached, %{commissioned: true})
      |> next(:ore_extracted, %{persisted: true, sufficient: true})
      |> next(:alloy_refined, %{settled: true, sufficient: true})
      |> next(:accept_make_it_fly)
      |> next(:drive_researched, %{validated: true, prerequisites_complete: true})
      |> next(:drive_fabricated, %{settled: true, component_id: "part"})
      |> next(:drive_fitted, %{component_id: "part", hull_id: "hull", verified: true})
      |> next(:yard_signoff, %{hull_id: "hull", verified: true})

    assert signed.step == 7
    assert :ignore = Groundside.apply(signed, event(:orbital_flight,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: true}))
    assert :ignore = Groundside.apply(signed, event(:orbital_flight, %{hull_id: "hull"}))

    completed = next(signed, :orbital_flight_confirmed,
      %{hull_id: "hull", airworthy_receipt: true, owns_hull: true, in_orbit: true})
    assert completed.step == Groundside.complete_step()
  end
end