defmodule Core.Inventory.CatalogTest do
  use ExUnit.Case, async: true

  alias Core.Capability
  alias Core.Capability.{Holder, Requirements, Step}
  alias Core.Inventory.{Catalog, ItemDefinition}

  defp suit do
    %ItemDefinition{
      id: "test_environmental_suit",
      name: "Environmental suit",
      category: :equipment,
      mass_g: 5_000,
      volume_ml: 8_000,
      requirements: %Requirements{
        id: "test_environmental_suit",
        category: :equipment,
        slot: :body,
        manufacture: %Step{technologies: ["test_sealed_systems"]}
      }
    }
  end

  defp ore do
    %ItemDefinition{
      id: "test_ore",
      name: "Ore",
      category: :material,
      mass_g: 1_000,
      volume_ml: 400,
      stack_limit: 20,
      requirements: %Requirements{id: "test_ore", category: :material}
    }
  end

  test "accepts individual equipment and stackable materials" do
    assert :ok = Catalog.validate([suit(), ore()])
    assert {:ok, item} = Catalog.fetch("test_ore", [suit(), ore()])
    assert item.stack_limit == 20
    assert :error = Catalog.fetch("unknown", [suit(), ore()])
  end

  test "rejects nonpositive or noninteger capacity units and stack limits" do
    item = %{ore() | mass_g: 0, volume_ml: 1.5, stack_limit: -1}

    assert {:error, reasons} = ItemDefinition.validate(item)
    assert :invalid_mass in reasons
    assert :invalid_volume in reasons
    assert :invalid_stack_limit in reasons
  end

  test "equippable items are not interchangeable stacks" do
    assert {:error, [:equippable_must_be_individual]} =
             ItemDefinition.validate(%{suit() | stack_limit: 2})
  end

  test "capability identity must match item identity and category" do
    item = %{suit() | requirements: ore().requirements}
    assert {:error, [:invalid_requirements]} = ItemDefinition.validate(item)
  end

  test "duplicate IDs fail closed" do
    assert {:error, [{:duplicate_id, "test_ore"}]} = Catalog.validate([ore(), ore()])
    assert :error = Catalog.fetch("test_ore", [ore(), ore()])
  end

  test "malformed catalog fails closed" do
    assert {:error, _} = Catalog.validate([ore(), %{}])
    assert {:error, _} = Catalog.validate(nil)
    assert :error = Catalog.fetch("test_ore", [ore(), %{}])
  end

  test "owning a suit grants no manufacturing knowledge" do
    requirements = suit().requirements

    holder =
      Holder.new(
        owned: %{"instance-1" => requirements.id},
        equipped: %{body: requirements.id}
      )

    assert Capability.can?(:equip, requirements, holder)
    assert Capability.can?(:benefit, requirements, holder)
    refute Capability.can?(:manufacture, requirements, holder)
  end
end
