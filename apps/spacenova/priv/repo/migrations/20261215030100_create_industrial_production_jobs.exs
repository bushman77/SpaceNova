defmodule SpaceNova.Repo.Migrations.CreateIndustrialProductionJobs do
  use Ecto.Migration

  def change do
    create table(:industrial_production_jobs) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :input_id, references(:industrial_inventories, on_delete: :delete_all), null: false
      add :output_id, references(:industrial_inventories, on_delete: :delete_all), null: false
      add :recipe_id, :string, null: false
      add :recipe_revision, :string, null: false
      add :facility_id, :string, null: false
      add :request_key, :string, null: false
      add :status, :string, null: false
      add :result, :map, null: false, default: %{}
      add :settled_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:industrial_production_jobs, [:user_id, :request_key])
    create index(:industrial_production_jobs, [:user_id, :status])

    create constraint(:industrial_production_jobs, :industrial_job_distinct_storage,
             check: "input_id <> output_id"
           )

    create constraint(:industrial_production_jobs, :industrial_job_status,
             check: """
             (status IN ('queued', 'cancelled') AND settled_at IS NULL)
             OR (status = 'settled' AND settled_at IS NOT NULL)
             """
           )
  end
end
