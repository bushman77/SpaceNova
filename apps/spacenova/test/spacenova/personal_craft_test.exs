defmodule SpaceNova.PersonalCraftTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures
  alias SpaceNova.IndustrialInventory, as: Inventory

  test "material grants merge, craft replay is idempotent and failures leave inventory intact" do
    pilot = player_account_fixture()
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)
    assert {:ok, {:granted, id}} = Inventory.grant(pilot.id, bag.id, "plant_fibre", 2, "a")
    assert {:ok, {:granted, ^id}} = Inventory.grant(pilot.id, bag.id, "plant_fibre", 2, "b")
    assert {:ok, %{entries: [%{quantity: 4, id: ^id}]}} = Inventory.personal_snapshot(pilot.id)
    assert {:error, :insufficient_materials} = Inventory.craft_personal(pilot.id, "basic_power_pack", "failed")
    assert {:ok, %{entries: [%{quantity: 4}]}} = Inventory.personal_snapshot(pilot.id)
    assert {:ok, {:crafted, crafted}} = Inventory.craft_personal(pilot.id, "fibre_wraps", "craft")
    assert {:ok, {:already_crafted, ^crafted}} = Inventory.craft_personal(pilot.id, "fibre_wraps", "craft")
    assert {:error, :request_key_conflict} = Inventory.craft_personal(pilot.id, "basic_cutter", "craft")
    assert {:ok, {:already_granted, ^id}} = Inventory.grant(pilot.id, bag.id, "plant_fibre", 2, "a")
    assert {:ok, %{entries: [%{id: ^crafted, item_id: "fibre_wraps", quantity: 1}]}} = Inventory.personal_snapshot(pilot.id)
  end
end
