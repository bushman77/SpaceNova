defmodule SpaceNova.Repo.Migrations.CreatePlacedEquipment do
  use Ecto.Migration

  def change do
    create table(:placed_equipment, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :inventory_id, :bigint, null: false
      add :source_entry_id, :uuid, null: false
      add :request_key, :string, null: false
      add :item_id, :string, null: false
      add :condition, :integer, null: false
      add :asset_key, :string, null: false
      add :asset_revision, :string, null: false
      add :model_sha256, :string, null: false
      add :manifest_sha256, :string, null: false
      add :region_id, :string, null: false
      add :surface_revision, :string, null: false
      add :x, :float, null: false
      add :y, :float, null: false
      add :z, :float, null: false
      add :yaw, :float, null: false
      add :bounds, :map, null: false
      add :interaction, :map, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:placed_equipment, [:user_id, :request_key])
    create index(:placed_equipment, [:region_id])
    create constraint(:placed_equipment, :placed_equipment_condition, check: "condition BETWEEN 1 AND 10000")
  end
end
