defmodule SpaceNova.IndustrialInventoryTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures

  alias Core.Capability.Requirements
  alias Core.Inventory.ItemDefinition
  alias SpaceNova.IndustrialInventory, as: Inventory

  defp opts do
    [
      catalog: [
        %ItemDefinition{
          id: "test_ore", name: "Ore", category: :material, mass_g: 100, volume_ml: 20,
          stack_limit: 10, requirements: %Requirements{id: "test_ore", category: :material}
        }
      ]
    ]
  end

  test "grant receipt survives transfer, and storage cannot be accessed by another pilot" do
    pilot = player_account_fixture()
    other = player_account_fixture()
    {:ok, personal} = Inventory.provision(pilot.id, "personal", "personal", 1000, 1000)
    {:ok, vehicle} = Inventory.provision(pilot.id, "vehicle", "test-rover", 1000, 1000)

    assert {:ok, {:granted, id}} =
             Inventory.grant(pilot.id, personal.id, "test_ore", 5, "test-source", opts())

    assert {:ok, :transferred} =
             Inventory.transfer(pilot.id, personal.id, vehicle.id, id, 5, opts())

    assert {:ok, {:already_granted, ^id}} =
             Inventory.grant(pilot.id, personal.id, "test_ore", 5, "test-source", opts())

    assert {:ok, %{entries: []}} = Inventory.snapshot(pilot.id, personal.id)
    assert {:ok, %{entries: [%{id: ^id, quantity: 5}]}} = Inventory.snapshot(pilot.id, vehicle.id)
    assert {:error, :storage_unavailable} = Inventory.snapshot(other.id, vehicle.id)
    assert {:error, :storage_unavailable} =
             Inventory.transfer(other.id, vehicle.id, personal.id, id, 1, opts())
  end

  test "failed capacity check rolls back grant receipt and leaves source unchanged" do
    pilot = player_account_fixture()
    {:ok, personal} = Inventory.provision(pilot.id, "personal", "personal", 1000, 1000)
    {:ok, tiny} = Inventory.provision(pilot.id, "vehicle", "tiny", 100, 100)

    assert {:error, _} = Inventory.grant(pilot.id, tiny.id, "test_ore", 5, "retry", opts())
    assert {:ok, {:granted, id}} =
             Inventory.grant(pilot.id, personal.id, "test_ore", 5, "retry", opts())

    assert {:error, _} = Inventory.transfer(pilot.id, personal.id, tiny.id, id, 5, opts())
    assert {:ok, %{entries: [%{id: ^id, quantity: 5}]}} = Inventory.snapshot(pilot.id, personal.id)
    assert {:ok, %{entries: []}} = Inventory.snapshot(pilot.id, tiny.id)
  end
end
