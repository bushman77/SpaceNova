defmodule SpaceNova.Repo.Migrations.CreateQuestInstances do
  use Ecto.Migration

  def change do
    create table(:quest_instances) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :mission_id, :string, null: false
      add :revision, :integer, null: false
      add :status, :string, null: false
      add :scope_kind, :string, null: false
      add :scope_id, :string
      add :data, :map, null: false
      add :accepted_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:quest_instances, [:user_id, :mission_id])

    create constraint(:quest_instances, :quest_instances_revision_positive,
             check: "revision > 0 AND length(trim(mission_id)) > 0"
           )

    create constraint(:quest_instances, :quest_instances_status_valid,
             check: """
             (status = 'active' AND completed_at IS NULL) OR
             (status = 'completed' AND completed_at IS NOT NULL AND completed_at >= accepted_at)
             """
           )

    create constraint(:quest_instances, :quest_instances_scope_valid,
             check: """
             (scope_kind = 'global' AND scope_id IS NULL) OR
             (scope_kind IN ('system', 'station') AND scope_id IS NOT NULL
               AND length(trim(scope_id)) > 0)
             """
           )
  end
end
