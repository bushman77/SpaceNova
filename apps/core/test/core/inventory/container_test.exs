defmodule Core.Inventory.ContainerTest do
  use ExUnit.Case, async: true

  alias Core.Capability.Requirements
  alias Core.Inventory.{Container, Entry, ItemDefinition}

  defp catalog do
    [
      %ItemDefinition{
        id: "ore", name: "Ore", category: :material, mass_g: 100, volume_ml: 20,
        stack_limit: 10, requirements: %Requirements{id: "ore", category: :material}
      },
      %ItemDefinition{
        id: "suit", name: "Suit", category: :equipment, mass_g: 500, volume_ml: 100,
        requirements: %Requirements{id: "suit", category: :equipment, slot: :body}
      }
    ]
  end

  defp empty(mass \\ 1_000, volume \\ 200),
    do: %Container{mass_limit_g: mass, volume_limit_ml: volume}

  defp ore, do: %Entry{id: "ore-1", item_id: "ore", quantity: 5, condition: 8000}
  defp suit, do: %Entry{id: "suit-1", item_id: "suit", quantity: 1}

  test "capacity uses exact mass and volume" do
    assert {:ok, loaded} = Container.add(empty(), ore(), catalog())
    assert {:ok, %{mass_g: 500, volume_ml: 100}} = Container.usage(loaded, catalog())
    assert {:error, _} = Container.add(empty(499), ore(), catalog())
    assert {:error, _} = Container.add(empty(1000, 99), ore(), catalog())
  end

  test "split transfer preserves quantity, condition and total mass" do
    {:ok, source} = Container.add(empty(), ore(), catalog())

    assert {:ok, left, right} =
             Container.transfer(source, empty(), "ore-1", 2, "ore-2", catalog())

    assert [%Entry{quantity: 3, id: "ore-1", condition: 8000}] = left.entries
    assert [%Entry{quantity: 2, id: "ore-2", condition: 8000}] = right.entries
  end

  test "whole transfer preserves identity and failed transfer changes nothing" do
    {:ok, source} = Container.add(empty(), ore(), catalog())
    assert {:error, _} = Container.transfer(source, empty(100), "ore-1", 5, "unused", catalog())
    assert {:ok, left, right} = Container.transfer(source, empty(), "ore-1", 5, nil, catalog())
    assert left.entries == []
    assert right.entries == [ore()]
  end

  test "equipment occupies a slot and cannot be transferred until unequipped" do
    {:ok, loaded} = Container.add(empty(), suit(), catalog())
    {:ok, worn} = Container.equip(loaded, "suit-1", catalog())
    assert [%Entry{slot: "body"}] = worn.entries
    assert {:error, _} = Container.transfer(worn, empty(), "suit-1", 1, nil, catalog())
    {:ok, carried} = Container.unequip(worn, "suit-1", catalog())
    assert {:ok, _, _} = Container.transfer(carried, empty(), "suit-1", 1, nil, catalog())
  end

  test "rejects duplicate slot, unknown item, duplicate ID and excessive stack" do
    {:ok, loaded} = Container.add(empty(), suit(), catalog())
    {:ok, loaded} = Container.add(loaded, %{suit() | id: "suit-2"}, catalog())
    {:ok, worn} = Container.equip(loaded, "suit-1", catalog())
    assert {:error, :slot_occupied} = Container.equip(worn, "suit-2", catalog())
    assert {:error, _} = Container.add(loaded, suit(), catalog())
    assert {:error, _} = Container.add(empty(), %{ore() | item_id: "unknown"}, catalog())
    assert {:error, _} = Container.add(empty(), %{ore() | quantity: 11}, catalog())
  end
  test "held slots require explicit compatible single-instance assignment" do
    catalog = Core.Inventory.Catalog.all()
    cutter = %Entry{id: "cutter",item_id: "basic_cutter",quantity: 1}
    {:ok, bag} = Container.add(empty(10_000,10_000),cutter,catalog)
    {:ok, bag} = Container.add(bag,%{cutter | id: "other"},catalog)
    assert {:error,:slot_required} = Container.equip(bag,"cutter",catalog)
    assert {:error,:incompatible_slot} = Container.equip(bag,"cutter",catalog,"hands")
    assert {:ok,worn} = Container.equip(bag,"cutter",catalog,"primary")
    assert {:error,:slot_occupied} = Container.equip(worn,"other",catalog,"primary")
    assert {:ok,both} = Container.equip(worn,"other",catalog,"secondary")
    assert {:error,:slot_occupied} = Container.equip(both,"cutter",catalog,"secondary")
    assert {:ok,carried} = Container.unequip(both,"other",catalog)
    assert {:ok,moved} = Container.equip(carried,"cutter",catalog,"secondary")
    assert Enum.find(moved.entries,&(&1.id=="cutter")).slot == "secondary"
    assert Container.usage(bag,catalog) == Container.usage(moved,catalog)
  end
end
