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
  test "polymer crafting stacks, replays once and is consumed by a power pack" do
    pilot = player_account_fixture()
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)

    for {id, quantity} <- [
          {"plant_fibre", 2}, {"polymer_scrap", 2}, {"scrap_metal", 3},
          {"copper_wire", 2}, {"salvaged_energy_cell", 2}
        ] do
      assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, id, quantity, "input-" <> id)
    end

    assert {:error, :insufficient_materials} =
             Inventory.craft_personal(pilot.id, "basic_power_pack", "early-pack")
    assert {:ok, {:crafted, first}} = Inventory.craft_personal(pilot.id, "basic_polymer", "poly-1")
    assert {:ok, {:already_crafted, ^first}} =
             Inventory.craft_personal(pilot.id, "basic_polymer", "poly-1")
    assert {:ok, {:crafted, ^first}} = Inventory.craft_personal(pilot.id, "basic_polymer", "poly-2")
    assert {:ok, {:already_crafted, ^first}} =
             Inventory.craft_personal(pilot.id, "basic_polymer", "poly-2")
    assert {:error, :request_key_conflict} =
             Inventory.craft_personal(pilot.id, "basic_power_pack", "poly-2")
    assert {:ok, %{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert [%{item_id: "basic_polymer", id: ^first, quantity: 2}] =
             Enum.filter(entries, &(&1.item_id == "basic_polymer"))
    refute Enum.any?(entries, &(&1.item_id in ["polymer_scrap", "plant_fibre"]))
    assert {:ok, {:crafted, pack}} =
             Inventory.craft_personal(pilot.id, "basic_power_pack", "pack")
    assert {:ok, %{entries: [%{id: ^pack, item_id: "basic_power_pack", quantity: 1}]}} =
             Inventory.personal_snapshot(pilot.id)
    assert {:ok, {:already_crafted, ^first}} =
             Inventory.craft_personal(pilot.id, "basic_polymer", "poly-2")
    assert SpaceNova.Skills.practice_counts(pilot.id) == %{chemistry: 2, energy_systems: 1}
    assert SpaceNova.Skills.competency(pilot.id, :chemistry) == 0
    assert SpaceNova.Skills.competency(pilot.id, :energy_systems) == 0
  end

  test "cutter crafting records mechanical work only on a new successful receipt" do
    pilot = player_account_fixture()
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)

    for {id, quantity} <- [
          {"plant_fibre", 2}, {"polymer_scrap", 1}, {"scrap_metal", 3}, {"copper_wire", 1}
        ] do
      assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, id, quantity, "input-" <> id)
    end

    assert {:ok, {:crafted, cutter}} = Inventory.craft_personal(pilot.id, "basic_cutter", "cutter")
    assert {:ok, {:already_crafted, ^cutter}} =
             Inventory.craft_personal(pilot.id, "basic_cutter", "cutter")
    assert SpaceNova.Skills.practice_counts(pilot.id) == %{mechanical_engineering: 1}
    assert SpaceNova.Skills.competency(pilot.id, :mechanical_engineering) == 0
  end
end
