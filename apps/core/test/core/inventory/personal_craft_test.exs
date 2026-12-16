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
      e("c", "copper_wire", 2), e("d", "salvaged_energy_cell", 2), e("e", "polymer_scrap", 2)])
    assert {:ok, result} = PersonalCraft.craft(original, "basic_power_pack", "pack", Catalog.all())
    assert [%Entry{id: "pack", item_id: "basic_power_pack", quantity: 1}] = result.entries
    assert {:ok, equipped} = Container.equip(result, "pack", Catalog.all())
    assert [%Entry{slot: "power_pack"}] = equipped.entries
    assert {:error, :insufficient_materials} = PersonalCraft.craft(result, "basic_power_pack", "another", Catalog.all())
    assert {:error, :recipe_unavailable} = PersonalCraft.craft(original, "arbitrary_item", "bad", Catalog.all())
  end
end
