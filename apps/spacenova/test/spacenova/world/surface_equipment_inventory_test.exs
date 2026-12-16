defmodule SpaceNova.World.SurfaceEquipmentInventoryTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.IndustrialInventory.Stack
  alias SpaceNova.Repo
  alias SpaceNova.World.SurfaceEquipment

  test "pack display names and charge are per instance and follow recharge without changing identity" do
    pilot = player_account_fixture()
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)
    assert {:ok, {:granted, used}} =
             Inventory.grant(pilot.id, bag.id, "basic_power_pack", 1, "used")
    assert {:ok, {:granted, fresh}} =
             Inventory.grant(pilot.id, bag.id, "basic_power_pack", 1, "fresh")
    assert {:ok, {:granted, fibre}} =
             Inventory.grant(pilot.id, bag.id, "plant_fibre", 1, "fibre")

    # Fixture: an ordinary, undamaged but partly discharged pack.
    Repo.get!(Stack, used) |> Ecto.Changeset.change(charge_j: 24_000) |> Repo.update!()
    assert {:ok, %{entries: entries}} = SurfaceEquipment.inventory(pilot.id)
    assert %{name: "Basic Power Pack", charge_j: 24_000, capacity_j: 60_000} =
             Enum.find(entries, &(&1.id == used))
    assert %{name: "Basic Power Pack", charge_j: 60_000, capacity_j: 60_000} =
             Enum.find(entries, &(&1.id == fresh))
    refute Map.has_key?(Enum.find(entries, &(&1.id == fibre)), :charge_j)

    Repo.get!(Stack, used) |> Ecto.Changeset.change(charge_j: 0) |> Repo.update!()
    assert {:ok, %{entries: entries}} = SurfaceEquipment.inventory(pilot.id)
    assert %{name: "Depleted Basic Power Pack", item_id: "basic_power_pack",
             charge_j: 0, condition: 10_000, slot: nil} =
             Enum.find(entries, &(&1.id == used))
    assert %{name: "Basic Power Pack", charge_j: 60_000} =
             Enum.find(entries, &(&1.id == fresh))

    assert {:ok, _} = Inventory.equip(pilot.id, bag.id, used)
    assert {:ok, %{entries: entries}} = SurfaceEquipment.inventory(pilot.id)
    assert %{name: "Depleted Basic Power Pack", charge_j: 0, slot: "power_pack"} =
             Enum.find(entries, &(&1.id == used))
    assert {:ok, %{charge_j: 60_000}} = Inventory.recharge_pack(pilot.id)
    assert {:ok, %{entries: entries}} = SurfaceEquipment.inventory(pilot.id)
    assert %{name: "Basic Power Pack", charge_j: 60_000, slot: "power_pack",
             item_id: "basic_power_pack", condition: 10_000} =
             Enum.find(entries, &(&1.id == used))
    assert {:ok, _} = Inventory.unequip(pilot.id, bag.id, used)
    assert {:ok, %{entries: entries}} = SurfaceEquipment.inventory(pilot.id)
    assert %{name: "Basic Power Pack", charge_j: 60_000, slot: nil} =
             Enum.find(entries, &(&1.id == used))
  end
end
