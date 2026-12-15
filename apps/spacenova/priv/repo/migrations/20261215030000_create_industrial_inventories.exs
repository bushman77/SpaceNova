defmodule SpaceNova.Repo.Migrations.CreateIndustrialInventories do
  use Ecto.Migration

  def change do
    create table(:industrial_inventories) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :anchor_id, :string, null: false
      add :mass_limit_g, :bigint, null: false
      add :volume_limit_ml, :bigint, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:industrial_inventories, [:user_id, :kind, :anchor_id])

    create constraint(:industrial_inventories, :industrial_inventory_capacity,
             check: "mass_limit_g >= 0 AND volume_limit_ml >= 0"
           )

    create constraint(:industrial_inventories, :industrial_inventory_kind,
             check: "kind IN ('personal', 'vehicle', 'base', 'industrial')"
           )

    create table(:industrial_inventory_entries, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :inventory_id, references(:industrial_inventories, on_delete: :delete_all), null: false
      add :item_id, :string, null: false
      add :quantity, :integer, null: false
      add :slot, :string
      add :condition, :integer, null: false, default: 10000
      timestamps(type: :utc_datetime_usec)
    end

    create index(:industrial_inventory_entries, [:inventory_id])
    create unique_index(:industrial_inventory_entries, [:inventory_id, :slot],
             where: "slot IS NOT NULL"
           )

    create constraint(:industrial_inventory_entries, :industrial_entry_quantity,
             check: "quantity > 0 AND (slot IS NULL OR quantity = 1)"
           )

    create constraint(:industrial_inventory_entries, :industrial_entry_condition,
             check: "condition BETWEEN 0 AND 10000"
           )

    create table(:industrial_inventory_grants) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :source_key, :string, null: false
      add :entry_id, :uuid, null: false
      add :item_id, :string, null: false
      add :quantity, :integer, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:industrial_inventory_grants, [:user_id, :source_key])
    create constraint(:industrial_inventory_grants, :industrial_grant_quantity, check: "quantity > 0")
  end
end
