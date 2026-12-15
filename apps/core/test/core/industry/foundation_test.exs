defmodule Core.Industry.FoundationTest do
  use ExUnit.Case, async: true

  alias Core.Capability.{Holder, Requirements, Step}
  alias Core.Industry.{Anchor, Extraction, Recipe}
  alias Core.Inventory.{Container, Entry, ItemDefinition}
  alias Core.Universe.SurfaceCoordinates

  defp item(id, category, slot, limit) do
    %ItemDefinition{
      id: id, name: id, category: category, mass_g: 100, volume_ml: 100,
      stack_limit: limit, requirements: %Requirements{id: id, category: category, slot: slot}
    }
  end

  defp catalog do
    [item("ore", :material, nil, 10), item("alloy", :material, nil, 10),
     item("cutter", :tool, :hand, 1)]
  end

  defp empty, do: %Container{mass_limit_g: 1000, volume_limit_ml: 1000}

  defp anchor do
    {:ok, address} = SurfaceCoordinates.from_lat_lon("earth", 45, -110)
    %Anchor{id: "test-seam", kind: :deposit, address: address, radius_m: 5,
      height_tolerance_m: 2, revision: "test-revision", commissioned: true}
  end

  defp facts(anchor) do
    %{connected: true, ground_supported: true, revision: anchor.revision,
      position: anchor.address, active_extraction: true, available_units: 2}
  end

  test "coordinates do not authorize an uncommissioned or stale site" do
    anchor = anchor()
    facts = facts(anchor)
    assert Anchor.accessible?(anchor, facts)
    refute Anchor.accessible?(%{anchor | commissioned: false}, facts)
    refute Anchor.accessible?(anchor, %{facts | revision: "stale"})
    refute Anchor.accessible?(anchor, %{facts | connected: false})
    {:ok, distant} = SurfaceCoordinates.advance(anchor.address, 20, 0)
    refute Anchor.accessible?(anchor, %{facts | position: distant})
  end

  test "active extraction requires a serviceable equipped tool and current session" do
    anchor = anchor()
    facts = facts(anchor)
    deposit = %Extraction{anchor: anchor, resource_id: "ore",
      tool_id: "cutter", units_per_pulse: 3}

    {:ok, carried} = Container.add(empty(), %Entry{id: "tool", item_id: "cutter", quantity: 1}, catalog())
    assert {:error, _} = Extraction.extract(deposit, carried, facts, "ore-1", catalog())
    {:ok, equipped} = Container.equip(carried, "tool", catalog())
    assert {:error, _} = Extraction.extract(deposit, equipped, %{facts | connected: false}, "ore-1", catalog())
    assert {:ok, mined, 2} = Extraction.extract(deposit, equipped, facts, "ore-1", catalog())
    assert Enum.any?(mined.entries, &(&1.item_id == "ore" and &1.quantity == 2))
  end

  test "batch consumes actual materials only after requirements and output capacity pass" do
    recipe = %Recipe{
      id: "refine",
      requirements: %Requirements{id: "refine", category: :process,
        manufacture: %Step{facility: :refinery, technologies: ["metallurgy"],
          materials: %{"ore" => 3}}},
      outputs: %{"alloy" => 2}
    }

    {:ok, input} = Container.add(empty(), %Entry{id: "ore-1", item_id: "ore", quantity: 5}, catalog())
    holder = Holder.new(technologies: ["metallurgy"], facilities: [:refinery])
    assert {:error, {:requirements, _}} = Recipe.settle(recipe, input, empty(), Holder.new(), catalog(), fn -> "alloy-1" end)
    assert {:error, _} = Recipe.settle(recipe, input, %{empty() | mass_limit_g: 100}, holder, catalog(), fn -> "alloy-1" end)
    assert {:ok, remaining, output} = Recipe.settle(recipe, input, empty(), holder, catalog(), fn -> "alloy-1" end)
    assert [%Entry{quantity: 2, item_id: "ore"}] = remaining.entries
    assert [%Entry{quantity: 2, item_id: "alloy"}] = output.entries
  end
end
