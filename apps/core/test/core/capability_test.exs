defmodule Core.CapabilityTest do
  use ExUnit.Case, async: true

  alias Core.Capability
  alias Core.Capability.{Holder, Requirements, Step}

  # The environmental suit from section 5's worked example.
  defp suit do
    %Requirements{
      id: "environmental_suit_mk2",
      category: :environmental_equipment,
      slot: :body,
      manufacture: %Step{
        technologies: ["sealed_environment_systems"],
        skills: %{environmental_science: 4, chemistry: 2},
        facility: :chemical_laboratory,
        materials: %{"polymer_weave" => 6, "refined_titanium" => 2}
      },
      repair: %Step{
        technologies: ["sealed_environment_systems"],
        skills: %{environmental_science: 2},
        tools: ["patch_kit"],
        materials: %{"polymer_weave" => 1}
      }
    }
  end

  # Everything the manufacturer has: the research, the competency, the
  # laboratory, the materials and the tools.
  defp maker(extra \\ []) do
    Holder.new(
      Keyword.merge(
        [
          owned: %{"patch-1" => "patch_kit"},
          technologies: ["sealed_environment_systems"],
          skills: %{environmental_science: 4, chemistry: 2},
          facilities: [:chemical_laboratory],
          materials: %{"polymer_weave" => 10, "refined_titanium" => 4}
        ],
        extra
      )
    )
  end

  describe "the worked example from section 5" do
    test "the maker can research, build, wear, mend and trade their own suit" do
      maker = maker(owned: %{"suit-1" => "environmental_suit_mk2", "patch-1" => "patch_kit"})
      worn = %Holder{maker | equipped: %{body: "environmental_suit_mk2"}}

      assert Capability.can?(:manufacture, suit(), maker)
      assert Capability.can?(:own, suit(), maker)
      assert Capability.can?(:equip, suit(), maker)
      assert Capability.can?(:benefit, suit(), worn)
      assert Capability.can?(:trade, suit(), maker)
    end

    test "the recipient is protected by a suit they could never have built" do
      # Player B receives the suit and holds no research, no competency, no
      # laboratory and no materials.
      recipient =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"}
        )

      assert Capability.can?(:own, suit(), recipient)
      assert Capability.can?(:equip, suit(), recipient)
      assert Capability.can?(:operate, suit(), recipient)
      assert Capability.can?(:benefit, suit(), recipient)
      assert Capability.can?(:trade, suit(), recipient)
    end

    test "and still cannot repair it or build another" do
      recipient =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"},
          condition: %{"suit-1" => 0.6}
        )

      refute Capability.can?(:manufacture, suit(), recipient)
      refute Capability.can?(:repair, suit(), recipient)

      manufacture = Capability.assess(:manufacture, suit(), recipient)
      assert {:technology, "sealed_environment_systems"} in manufacture.missing
      assert {:skill, :environmental_science, 4, 0} in manufacture.missing
      assert {:facility, :chemical_laboratory} in manufacture.missing
      assert {:material, "polymer_weave", 6, 0} in manufacture.missing

      repair = Capability.assess(:repair, suit(), recipient)
      assert {:technology, "sealed_environment_systems"} in repair.missing
      assert {:tool, "patch_kit"} in repair.missing
    end

    test "until the recipient satisfies the prerequisites themselves" do
      qualified =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2", "patch-1" => "patch_kit"},
          condition: %{"suit-1" => 0.6},
          technologies: ["sealed_environment_systems"],
          skills: %{environmental_science: 2},
          materials: %{"polymer_weave" => 3}
        )

      assert Capability.can?(:repair, suit(), qualified)
      # Repair competency is not manufacturing competency: still short on
      # chemistry, the laboratory and titanium.
      refute Capability.can?(:manufacture, suit(), qualified)
    end
  end

  describe "ownership and use are never gated on knowledge" do
    test "a pilot with no research at all can own, wear and benefit" do
      bare =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"}
        )

      assert MapSet.size(bare.technologies) == 0
      assert Capability.assess(:own, suit(), bare).missing == []
      assert Capability.assess(:equip, suit(), bare).missing == []
      assert Capability.assess(:benefit, suit(), bare).missing == []
    end

    test "the requirements struct cannot express a research gate on ownership" do
      # Structural guarantee: section 5 forbids gating basic ownership or use to
      # enforce progression, so there is no field capable of saying it.
      fields = %Requirements{id: "x", category: :tool} |> Map.from_struct() |> Map.keys()

      refute :required_technologies in fields
      refute :owning_technologies in fields
      refute :required_level in fields
    end
  end

  describe "manufacturing" do
    test "does not require owning one, so the first of a thing is possible" do
      maker = maker()

      refute Holder.owns?(maker, "environmental_suit_mk2")
      assert Capability.can?(:manufacture, suit(), maker)
    end

    test "needs every requirement, and names each one that is absent" do
      for {holder, expected} <- [
            {maker(technologies: []), {:technology, "sealed_environment_systems"}},
            {maker(facilities: []), {:facility, :chemical_laboratory}},
            {maker(skills: %{environmental_science: 1, chemistry: 2}),
             {:skill, :environmental_science, 4, 1}},
            {maker(materials: %{"polymer_weave" => 6}),
             {:material, "refined_titanium", 2, 0}}
          ] do
        assessment = Capability.assess(:manufacture, suit(), holder)
        refute assessment.allowed?
        assert expected in assessment.missing
      end
    end

    test "is refused outright for something pilots cannot build" do
      alien = %Requirements{id: "derelict_reactor", category: :machinery, manufacture: nil}

      assessment = Capability.assess(:manufacture, alien, maker())
      refute assessment.allowed?
      assert assessment.missing == [{:not_manufacturable, "derelict_reactor"}]
      refute Requirements.manufacturable?(alien)
    end
  end

  describe "repair" do
    test "needs something actually damaged to work on" do
      intact =
        maker(owned: %{"suit-1" => "environmental_suit_mk2", "patch-1" => "patch_kit"})

      assessment = Capability.assess(:repair, suit(), intact)
      refute assessment.allowed?
      assert {:nothing_to_repair, "environmental_suit_mk2"} in assessment.missing
    end

    test "proceeds once an owned instance is damaged" do
      damaged = %Holder{
        maker(owned: %{"suit-1" => "environmental_suit_mk2", "patch-1" => "patch_kit"})
        | condition: %{"suit-1" => 0.4}
      }

      assert Capability.can?(:repair, suit(), damaged)
    end

    test "consumes materials but only holds tools" do
      without_tool = %Holder{
        maker(owned: %{"suit-1" => "environmental_suit_mk2"})
        | condition: %{"suit-1" => 0.4}
      }

      assessment = Capability.assess(:repair, suit(), without_tool)
      assert {:tool, "patch_kit"} in assessment.missing
      refute Enum.any?(assessment.missing, &match?({:material, "polymer_weave", _, _}, &1))
    end

    test "is refused outright for something pilots cannot mend" do
      sealed = %Requirements{id: "sealed_unit", category: :machinery, repair: nil}

      assert Capability.assess(:repair, sealed, maker()).missing ==
               [{:not_repairable, "sealed_unit"}]

      refute Requirements.repairable?(sealed)
    end
  end

  describe "equipping and benefiting" do
    test "a thing with no slot is not equippable and confers nothing" do
      ore = %Requirements{id: "titanium_ore", category: :raw_material, slot: nil}
      holder = Holder.new(owned: %{"ore-1" => "titanium_ore"})

      assert Capability.can?(:own, ore, holder)
      assert {:not_equippable, "titanium_ore"} in Capability.assess(:equip, ore, holder).missing
      assert {:not_equippable, "titanium_ore"} in Capability.assess(:benefit, ore, holder).missing
    end

    test "an occupied slot blocks the swap and names what is in it" do
      holder =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "mining_hardsuit"}
        )

      assessment = Capability.assess(:equip, suit(), holder)
      refute assessment.allowed?
      assert {:slot_occupied, :body, "mining_hardsuit"} in assessment.missing
    end

    test "re-equipping what is already worn is not an error" do
      holder =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"}
        )

      assert Capability.can?(:equip, suit(), holder)
    end

    test "owning a suit is not wearing it" do
      holder = Holder.new(owned: %{"suit-1" => "environmental_suit_mk2"})

      assert Capability.can?(:own, suit(), holder)
      assert {:not_equipped, "environmental_suit_mk2"} in
               Capability.assess(:benefit, suit(), holder).missing
    end

    test "a wrecked suit protects nobody, even worn" do
      wrecked =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"},
          condition: %{"suit-1" => 0.0}
        )

      assessment = Capability.assess(:benefit, suit(), wrecked)
      refute assessment.allowed?
      assert {:unserviceable, "environmental_suit_mk2"} in assessment.missing
    end

    test "the serviceable threshold is a caller's decision, not a constant" do
      worn_thin =
        Holder.new(
          owned: %{"suit-1" => "environmental_suit_mk2"},
          equipped: %{body: "environmental_suit_mk2"},
          condition: %{"suit-1" => 0.2}
        )

      assert Capability.can?(:benefit, suit(), worn_thin)
      refute Capability.can?(:benefit, suit(), worn_thin, serviceable_above: 0.5)
    end
  end

  describe "operating" do
    test "needs nothing for ordinary equipment" do
      assert Capability.can?(:operate, suit(), Holder.new())
    end

    test "is enforced where a machine genuinely justifies it" do
      rig = %Requirements{
        id: "deep_bore_rig",
        category: :mining_equipment,
        operating_skills: %{mining: 5},
        operating_note: "Uncontrolled bore collapse endangers the whole site."
      }

      refute Capability.can?(:operate, rig, Holder.new(skills: %{mining: 3}))
      assert Capability.can?(:operate, rig, Holder.new(skills: %{mining: 5}))
    end
  end

  describe "trade" do
    test "needs ownership, a tradeable thing and permission to transfer" do
      owner = Holder.new(owned: %{"suit-1" => "environmental_suit_mk2"})
      assert Capability.can?(:trade, suit(), owner)

      restricted = %Holder{owner | transfer_permission: false}

      assert {:no_transfer_permission, "environmental_suit_mk2"} in
               Capability.assess(:trade, suit(), restricted).missing

      bound = %Requirements{suit() | tradeable: false}
      assert {:not_tradeable, "environmental_suit_mk2"} in
               Capability.assess(:trade, bound, owner).missing
    end

    test "is refused for something the pilot does not own" do
      assert {:not_owned, "environmental_suit_mk2"} in
               Capability.assess(:trade, suit(), Holder.new()).missing
    end
  end

  describe "failing closed" do
    test "an unrecognized discipline in a recipe is never satisfied" do
      bogus = %Requirements{
        id: "thing",
        category: :tool,
        manufacture: %Step{skills: %{alchemy: 1}}
      }

      assessment = Capability.assess(:manufacture, bogus, Holder.new(skills: %{alchemy: 99}))
      refute assessment.allowed?
      assert {:unknown_discipline, :alchemy} in assessment.missing
    end

    test "an unknown capability is refused rather than permitted" do
      assessment = Capability.assess(:teleport, suit(), Holder.new())
      refute assessment.allowed?
      assert assessment.missing == [{:unknown_capability, :teleport}]
    end

    test "a holder built from nothing can do nothing but be described" do
      empty = Holder.new()

      for action <- Capability.actions() -- [:operate] do
        refute Capability.can?(action, suit(), empty), "#{action} must be refused"
      end
    end
  end

  test "assess_all reports the whole section 5 table for one thing" do
    recipient =
      Holder.new(
        owned: %{"suit-1" => "environmental_suit_mk2"},
        equipped: %{body: "environmental_suit_mk2"}
      )

    table = Capability.assess_all(suit(), recipient)

    assert Map.keys(table) |> Enum.sort() == Enum.sort(Capability.actions())
    assert table.own.allowed?
    assert table.equip.allowed?
    assert table.benefit.allowed?
    assert table.trade.allowed?
    refute table.manufacture.allowed?
    refute table.repair.allowed?
  end

  test "an empty step requires nothing, and says so" do
    assert Step.trivial?(%Step{})
    refute Step.trivial?(%Step{technologies: ["x"]})
    refute Step.trivial?(%Step{facility: :research_bench})
  end

  test "ownership is of instances, so identical things are tracked separately" do
    holder =
      Holder.new(
        owned: %{
          "suit-1" => "environmental_suit_mk2",
          "suit-2" => "environmental_suit_mk2",
          "patch-1" => "patch_kit"
        }
      )

    assert Holder.instances_of(holder, "environmental_suit_mk2") == ["suit-1", "suit-2"]
    assert Holder.instances_of(holder, "patch_kit") == ["patch-1"]
    assert Holder.instances_of(holder, "absent") == []
  end
end
