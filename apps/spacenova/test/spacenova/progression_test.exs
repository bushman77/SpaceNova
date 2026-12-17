defmodule SpaceNova.ProgressionTest do
  use ExUnit.Case, async: true

  alias Core.Technology.{Definition, Knowledge, RegionalCatalog}
  alias SpaceNova.Progression

  test "new pilots see public Earth research and independent skill records" do
    assert {:ok, view} =
             Progression.project(RegionalCatalog.all(), Knowledge.new(), %{mining: 3, chemistry: 2})
    assert view.available
    assert length(view.technologies) == 6
    assert %{state: "opportunity", dependencies: [], site: "Sol / Earth"} =
             Enum.find(view.technologies, &(&1.id == "engineering.foundation"))
    refute Enum.any?(view.technologies, &(&1.id == "sol.earth.drive_restoration"))
    assert %{dependencies: ["engineering.foundation"], state: "opportunity"} =
             Enum.find(view.technologies, &(&1.id == "construction.basic_masonry"))
    assert length(view.skills) == 15
    assert %{competency: 0, practice_events: 3} = Enum.find(view.skills, &(&1.id == "mining"))
    assert %{competency: 0, practice_events: 2} = Enum.find(view.skills, &(&1.id == "chemistry"))
  end

  test "evidence reveals technology without granting knowledge or eligibility" do
    knowledge = Knowledge.new(evidence: ["drive_specification_plate"], researched: ["engineering.foundation"])
    assert {:ok, view} = Progression.project(RegionalCatalog.all(), knowledge, %{})
    assert %{state: "researched"} = Enum.find(view.technologies, &(&1.id == "engineering.foundation"))
    assert %{state: "opportunity", dependencies: deps, blockers: blockers} =
             Enum.find(view.technologies, &(&1.id == "sol.earth.drive_restoration"))
    assert "energy.storage" in deps
    assert Enum.any?(blockers, &(&1.kind == "facility"))
  end

  test "an undiscovered prerequisite identity is redacted even inside an OR expression" do
    definitions = [
      %Definition{id: "secret_root", discipline: :mining, hidden: true, evidence: ["secret_evidence"]},
      %Definition{id: "public_root", discipline: :mining},
      %Definition{id: "public_child", discipline: :mining,
        prerequisites: {:any_of, ["secret_root", "public_root"]}}
    ]

    assert {:ok, view} = Progression.project(definitions, Knowledge.new(), %{})
    refute inspect(view) =~ "secret_root"
    refute inspect(view) =~ "secret_evidence"
    assert %{dependencies: ["public_root"], prerequisites: %{mode: "any", children: children}} =
             Enum.find(view.technologies, &(&1.id == "public_child"))
    assert Enum.any?(children, &(&1.kind == "undiscovered"))

    assert {:ok, revealed} = Progression.project(definitions, Knowledge.new(evidence: ["secret_evidence"]), %{})
    assert %{dependencies: ["secret_root", "public_root"]} =
             Enum.find(revealed.technologies, &(&1.id == "public_child"))
  end
end
