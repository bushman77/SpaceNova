defmodule Core.Technology.CatalogTest do
  use ExUnit.Case, async: true

  alias Core.Technology.Catalog
  alias Core.Technology.Definition

  # The illustrative graph from the design documents. It lives here rather than
  # in the catalog so that it proves the engine without becoming content: no
  # technology identity below is approved, and the shipped catalog is empty.
  defp sol do
    [
      technology("precision_electronics", :electronics),
      technology("metallurgy_fundamentals", :metallurgy),
      technology("industrial_fabrication", :mechanical_engineering,
        prerequisites: {:all_of, ["metallurgy_fundamentals"]}
      ),
      technology("power_distribution", :energy_systems,
        prerequisites: {:all_of, ["precision_electronics"]}
      )
    ]
  end

  defp cross_system do
    sol() ++
      [
        technology("unfamiliar_mineral", :xenoscience, hidden: true, evidence: ["mineral_sample"]),
        technology("material_characterization", :metallurgy,
          prerequisites: {:all_of, ["unfamiliar_mineral"]},
          required_facility: :metallurgical_laboratory,
          hidden: true,
          evidence: ["mineral_sample"]
        ),
        technology("exotic_alloy_processing", :metallurgy,
          prerequisites: {:all_of, ["material_characterization", "industrial_fabrication"]},
          required_facility: :metallurgical_laboratory,
          required_skills: %{metallurgy: 4}
        ),
        technology("advanced_energy_storage", :energy_systems,
          prerequisites: {:all_of, ["power_distribution"]}
        ),
        technology("experimental_reactor", :energy_systems,
          prerequisites:
            {:all_of,
             ["exotic_alloy_processing", "advanced_energy_storage", "precision_electronics"]},
          evidence: ["reactor_prototype_validated"],
          required_facility: :physics_laboratory,
          required_skills: %{energy_systems: 5, electronics: 3},
          unlocks: ["experimental_reactor_recipe", "experimental_reactor_repair"],
          hidden: true
        )
      ]
  end

  defp technology(id, discipline, fields \\ []) do
    struct!(%Definition{id: id, discipline: discipline}, fields)
  end

  defp problems(definitions, opts \\ []) do
    assert {:error, found} = Catalog.validate(definitions, opts)
    found
  end

  test "the shipped catalog is empty, so no technology content is approved by default" do
    assert Catalog.all() == []
    assert Catalog.validate(Catalog.all()) == :ok
  end

  test "a sound cross-system graph validates" do
    assert Catalog.validate(cross_system()) == :ok
  end

  test "requirement expressions flatten to the identifiers they reference" do
    requirement =
      {:all_of, ["a", {:any_of, ["b", "c"]}, {:all_of, [{:any_of, ["d"]}, "b"]}]}

    assert Catalog.requirement_ids(requirement) == ["a", "b", "c", "d"]
    assert Catalog.requirement_ids({:all_of, []}) == []
    assert Catalog.requirement_ids("solo") == ["solo"]
  end

  describe "satisfaction" do
    test "a root with no prerequisites is satisfied by nothing at all" do
      assert Catalog.satisfied?({:all_of, []}, [])
    end

    test "an empty any-of group can never be satisfied" do
      refute Catalog.satisfied?({:any_of, []}, ["anything"])
    end

    test "all-of needs every member and any-of needs one" do
      assert Catalog.satisfied?({:all_of, ["a", "b"]}, ["a", "b"])
      refute Catalog.satisfied?({:all_of, ["a", "b"]}, ["a"])
      assert Catalog.satisfied?({:any_of, ["a", "b"]}, ["b"])
      refute Catalog.satisfied?({:any_of, ["a", "b"]}, ["c"])
    end

    test "nested groups describe genuinely different routes to the same knowledge" do
      requirement = {:all_of, ["base", {:any_of, ["kiln_access", "orbital_furnace"]}]}

      assert Catalog.satisfied?(requirement, ["base", "kiln_access"])
      assert Catalog.satisfied?(requirement, ["base", "orbital_furnace"])
      refute Catalog.satisfied?(requirement, ["base"])
      refute Catalog.satisfied?(requirement, ["kiln_access"])
    end

    test "a malformed expression fails closed rather than opening the node" do
      refute Catalog.satisfied?({:some_of, ["a"]}, ["a"])
      refute Catalog.satisfied?(:nonsense, ["a"])
      refute Catalog.satisfied?(nil, ["a"])
    end
  end

  describe "catalog validation rejects" do
    test "duplicate identifiers" do
      duplicated = sol() ++ [technology("precision_electronics", :electronics)]
      assert {:duplicate_id, "precision_electronics"} in problems(duplicated)
    end

    test "a prerequisite that does not exist" do
      broken = [technology("alloy", :metallurgy, prerequisites: {:all_of, ["no_such_tech"]})]
      assert {:missing_prerequisite, "alloy", "no_such_tech"} in problems(broken)
    end

    test "a technology listed twice in the same prerequisite group" do
      repeated = [
        technology("root", :electronics),
        technology("child", :electronics, prerequisites: {:all_of, ["root", "root"]})
      ]

      assert {:duplicate_edge, "child", "root"} in problems(repeated)
    end

    test "a self-dependency" do
      looped = [technology("self", :electronics, prerequisites: {:all_of, ["self"]})]
      assert {:self_dependency, "self"} in problems(looped)
    end

    test "a dependency cycle, reported once from its smallest identifier" do
      cyclic = [
        technology("beta", :electronics, prerequisites: {:all_of, ["gamma"]}),
        technology("gamma", :electronics, prerequisites: {:all_of, ["alpha"]}),
        technology("alpha", :electronics, prerequisites: {:all_of, ["beta"]})
      ]

      found = problems(cyclic)
      cycles = Enum.filter(found, &match?({:circular_dependency, _}, &1))

      assert cycles == [{:circular_dependency, ["alpha", "beta", "gamma"]}]
    end

    test "a cycle identically however the catalog happens to be ordered" do
      first = [
        technology("beta", :electronics, prerequisites: {:all_of, ["alpha"]}),
        technology("alpha", :electronics, prerequisites: {:all_of, ["beta"]})
      ]

      second = Enum.reverse(first)

      assert Enum.filter(problems(first), &match?({:circular_dependency, _}, &1)) ==
               Enum.filter(problems(second), &match?({:circular_dependency, _}, &1))
    end

    test "an unknown facility" do
      wrong = [technology("x", :electronics, required_facility: :tea_room)]
      assert {:invalid_facility, "x", :tea_room} in problems(wrong)
    end

    test "an unknown discipline" do
      wrong = [technology("x", :alchemy)]
      assert {:invalid_discipline, "x", :alchemy} in problems(wrong)
    end

    test "a skill requirement naming an unknown discipline" do
      wrong = [technology("x", :electronics, required_skills: %{alchemy: 2})]
      assert {:invalid_skill, "x", :alchemy} in problems(wrong)
    end

    test "a skill requirement above the discipline ceiling or below zero" do
      assert {:invalid_skill_level, "x", :electronics, 99} in
               problems([technology("x", :electronics, required_skills: %{electronics: 99})])

      assert {:invalid_skill_level, "y", :electronics, -1} in
               problems([technology("y", :electronics, required_skills: %{electronics: -1})])
    end

    test "a prerequisite group that can never be satisfied" do
      impossible = [technology("x", :electronics, prerequisites: {:any_of, []})]
      assert {:unsatisfiable_group, "x"} in problems(impossible)
    end

    test "a malformed prerequisite expression" do
      malformed = [technology("x", :electronics, prerequisites: {:some_of, ["a"]})]
      assert Enum.any?(problems(malformed), &match?({:malformed_requirement, "x", _}, &1))
    end

    test "a node no sequence of research could reach" do
      stranded = [
        technology("root", :electronics),
        technology("gate", :electronics, prerequisites: {:any_of, []}),
        technology("beyond", :electronics, prerequisites: {:all_of, ["gate"]})
      ]

      found = problems(stranded)
      assert {:unreachable, "gate"} in found
      assert {:unreachable, "beyond"} in found
      refute {:unreachable, "root"} in found
    end

    test "a blank or non-string identifier" do
      assert {:blank_id, "  "} in problems([technology("  ", :electronics)])
      assert Enum.any?(problems([technology(:atom_id, :electronics)]), &match?({:invalid_id, _}, &1))
    end

    test "a malformed unlock and a repeated one" do
      wrong = [technology("x", :electronics, unlocks: ["good", "good", 42])]
      found = problems(wrong)
      assert {:duplicate_unlock, "x", "good"} in found
      assert Enum.any?(found, &match?({:invalid_unlock, "x", _}, &1))
    end

    test "malformed evidence" do
      wrong = [technology("x", :electronics, evidence: [""])]
      assert Enum.any?(problems(wrong), &match?({:invalid_evidence, "x", _}, &1))
    end

    test "anything that is not a technology definition" do
      assert Enum.any?(problems([%{id: "x"}]), &match?({:not_a_definition, _}, &1))
    end

    test "a catalog that is not a list" do
      assert {:error, [{:not_a_catalog, :expected_a_list}]} = Catalog.validate(%{})
    end
  end

  describe "unlock references" do
    test "are not checked while the recipe catalog does not exist" do
      assert Catalog.validate([technology("x", :electronics, unlocks: ["not_a_real_recipe"])]) ==
               :ok
    end

    test "are checked once a caller supplies the known recipe set" do
      definitions = [technology("x", :electronics, unlocks: ["real_recipe", "typo_recipe"])]

      assert {:unknown_unlock, "x", "typo_recipe"} in
               problems(definitions, recipes: ["real_recipe"])

      assert Catalog.validate(definitions, recipes: ["real_recipe", "typo_recipe"]) == :ok
    end
  end

  describe "a cycle hides its consequences" do
    test "unreachability is not reported while references are still broken" do
      broken = [
        technology("a", :electronics, prerequisites: {:all_of, ["missing"]}),
        technology("b", :electronics, prerequisites: {:all_of, ["a"]})
      ]

      found = problems(broken)
      assert {:missing_prerequisite, "a", "missing"} in found
      refute Enum.any?(found, &match?({:unreachable, _}, &1))
    end
  end

  test "problems are deduplicated and ordered the same way every run" do
    messy = sol() ++ sol()
    assert problems(messy) == Enum.sort(Enum.uniq(problems(messy)))
  end

  test "lookup finds definitions by identifier and refuses anything else" do
    catalog = cross_system()
    assert {:ok, %Definition{id: "experimental_reactor"}} = Catalog.fetch("experimental_reactor", catalog)
    assert Catalog.fetch("absent", catalog) == :error
    assert Catalog.fetch(:experimental_reactor, catalog) == :error
    assert Catalog.fetch(nil, catalog) == :error
    assert map_size(Catalog.index(catalog)) == length(catalog)
  end
end
