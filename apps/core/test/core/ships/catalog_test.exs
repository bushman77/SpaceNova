defmodule Core.Ships.CatalogTest do
  use ExUnit.Case, async: true

  alias Core.Equipment.Catalog, as: EquipmentCatalog
  alias Core.Ships.Catalog, as: ShipCatalog

  test "provides initial ships with all authoritative base statistics" do
    assert {:ok, spacenova} = ShipCatalog.fetch(1)
    assert spacenova.name == "SpaceNova"
    assert spacenova.hit_points == 300
    assert spacenova.shields == 0
    assert spacenova.speed == 320
    assert spacenova.damage == 10
    assert spacenova.cargo_capacity == 4
    assert spacenova.forward_shield_class == 1
    assert spacenova.aft_shield_class == 0
    assert spacenova.missile_tube
    assert spacenova.cargo_pods == 4
    assert spacenova.laser_slots == 1
    assert spacenova.generator_slots == 1
  end

  test "provides laser, speed generator, and shield definitions" do
    assert {:ok, laser} = EquipmentCatalog.fetch("lf3")
    assert laser.category == :laser
    assert laser.damage == 150

    assert {:ok, generator} = EquipmentCatalog.fetch("g2")
    assert generator.category == :generator
    assert generator.speed == 4

    assert {:ok, shield} = EquipmentCatalog.fetch("bo2")
    assert shield.category == :shield
    assert shield.shields == 10_000
  end

  test "reports unknown definitions without inventing fallback data" do
    assert :error = ShipCatalog.fetch(999)
    assert :error = EquipmentCatalog.fetch("unknown")
  end
end
