defmodule Core.Inventory.PersonalCraftTest do
  use ExUnit.Case, async: true
  alias Core.Inventory.{Catalog, Container, Entry, PersonalCraft}

  defp bag(entries), do: %Container{mass_limit_g: 100_000, volume_limit_ml: 100_000, entries: entries}
  defp e(id, item, n, condition \\ 10_000), do: %Entry{id: id, item_id: item, quantity: n, condition: condition}

  test "compact preserves condition, limits, and quantity" do
    original = bag([e("a", "plant_fibre", 90), e("b", "plant_fibre", 20),
      e("c", "plant_fibre", 4, 8000)])
    assert {:ok, merged} = Container.compact_materials(original, Catalog.all())
    assert Enum.map(merged.entries, &{&1.id, &1.quantity}) == [{"a", 100}, {"b", 10}, {"c", 4}]
    assert Container.usage(original, Catalog.all()) == Container.usage(merged, Catalog.all())
  end

  test "craft consumes split inputs and returns one individual power pack" do
    original = bag([e("a", "scrap_metal", 1), e("b", "scrap_metal", 2),
      e("c", "copper_wire", 2), e("d", "salvaged_energy_cell", 2), e("e", "polymer_scrap", 2),
      e("f", "plant_fibre", 2)])
    assert {:error, :insufficient_materials} =
             PersonalCraft.craft(original, "basic_power_pack", "pack", Catalog.all())
    assert {:ok, first} = PersonalCraft.craft(original, "basic_polymer", "poly-1", Catalog.all())
    assert {:ok, second} = PersonalCraft.craft(first, "basic_polymer", "poly-2", Catalog.all())
    assert [%Entry{id: "poly-1", quantity: 2}] =
             Enum.filter(second.entries, &(&1.item_id == "basic_polymer"))
    refute Enum.any?(second.entries, &(&1.item_id in ["plant_fibre", "polymer_scrap"]))
    assert {:ok, result} = PersonalCraft.craft(second, "basic_power_pack", "pack", Catalog.all())
    assert [%Entry{id: "pack", item_id: "basic_power_pack", quantity: 1}] = result.entries
    assert {:ok, equipped} = Container.equip(result, "pack", Catalog.all())
    assert [%Entry{slot: "power_pack"}] = equipped.entries
    assert {:error, :insufficient_materials} = PersonalCraft.craft(result, "basic_power_pack", "another", Catalog.all())
    assert {:error, :recipe_unavailable} = PersonalCraft.craft(original, "arbitrary_item", "bad", Catalog.all())
  end
  test "basic polymer is a stackable material with an ungated personal recipe" do
    catalog = Catalog.all()
    assert {:ok, %{category: :material, stack_limit: 100}} =
             Catalog.fetch("basic_polymer", catalog)

    recipes = PersonalCraft.recipes(catalog)
    polymer = Enum.find(recipes, &(&1.id == "basic_polymer"))
    assert Map.new(polymer.inputs, &{&1.item_id, &1.quantity}) ==
             %{"plant_fibre" => 1, "polymer_scrap" => 1}
    pack = Enum.find(recipes, &(&1.id == "basic_power_pack"))
    assert Map.new(pack.inputs, &{&1.item_id, &1.quantity}) ==
             %{"basic_polymer" => 2, "scrap_metal" => 3, "copper_wire" => 2,
               "salvaged_energy_cell" => 2}
    assert {:error, :insufficient_materials} =
             PersonalCraft.craft(bag([e("a", "polymer_scrap", 1)]), "basic_polymer", "p", catalog)
  end

  test "portable research bench and projector are starter crafts; projector fits either held slot" do
    catalog = Catalog.all()
    original = bag([e("a", "scrap_metal", 5), e("b", "branch", 2),
      e("c", "copper_wire", 2), e("d", "salvaged_energy_cell", 1), e("e", "basic_polymer", 1)])
    assert {:ok, after_bench} = PersonalCraft.craft(original, "basic_research_bench", "bench", catalog)
    assert {:ok, after_projector} = PersonalCraft.craft(after_bench, "construction_projector", "projector", catalog)
    assert {:ok, equipped} = Container.equip(after_projector, "projector", catalog, "secondary")
    assert [%Entry{slot: "secondary", item_id: "construction_projector"}] =
      Enum.filter(equipped.entries, &(&1.id == "projector"))
    assert Enum.any?(equipped.entries, &(&1.item_id == "basic_research_bench"))
  end
  test "a territorial claim is a single placeable equipment kit made from starter salvage" do
    catalog = Catalog.all()
    original = bag([e("a", "scrap_metal", 3), e("b", "basic_polymer", 1),
      e("c", "copper_wire", 1), e("d", "salvaged_energy_cell", 1)])
    assert {:ok, %{category: :equipment, stack_limit: 1, held_slots: []}} =
      Catalog.fetch("territorial_claim", catalog)
    assert {:ok, result} = PersonalCraft.craft(original, "territorial_claim", "claim", catalog)
    assert [%Entry{id: "claim", item_id: "territorial_claim", quantity: 1, slot: nil}] = result.entries
  end
  test "starter recipes expose purposeful crafting groups without changing inventory categories" do
    recipes = PersonalCraft.recipes(Catalog.all())
    assert Map.new(recipes, &{&1.id, &1.group}) == %{
      "basic_polymer" => "materials",
      "basic_power_pack" => "power",
      "basic_cutter" => "tools",
      "basic_research_bench" => "field_equipment",
      "territorial_claim" => "field_equipment",
      "construction_projector" => "tools",
      "fibre_wraps" => "wearables",
      "improvised_boots" => "wearables",
      "scrap_vest" => "wearables",
      "utility_sling" => "wearables"
    }
    assert {:ok, %{category: :equipment}} = Catalog.fetch("territorial_claim", Catalog.all())
  end
end
