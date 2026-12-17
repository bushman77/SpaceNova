defmodule SpaceNova.Repo.Migrations.CreateTerritorialClaims do
  use Ecto.Migration

  def change do
    create table(:territorial_claims, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :user_id, references(:player_accounts, on_delete: :restrict), null: false
      add :source_entry_id, :uuid, null: false
      add :request_key, :string, null: false
      add :region_id, :string, null: false
      add :surface_revision, :string, null: false
      add :x, :float, null: false
      add :y, :float, null: false
      add :z, :float, null: false
      add :yaw, :float, null: false
      timestamps(type: :utc_datetime_usec)
    end
    create unique_index(:territorial_claims, [:user_id, :region_id])
    create unique_index(:territorial_claims, [:user_id, :request_key])
    create index(:territorial_claims, [:region_id])
  end
end
