defmodule SpaceNova.Repo.Migrations.AddStagedResearchTrials do
  use Ecto.Migration

  def change do
    alter table(:player_technologies) do
      add :lifecycle_stage, :string
      add :facility_id, :string
      add :definition_revision, :string
      add :trial_proofs, :map, null: false, default: %{}
    end

    create constraint(:player_technologies, :player_technology_trial_state,
             check: """
             (lifecycle_stage IS NULL AND facility_id IS NULL AND definition_revision IS NULL)
             OR (facility_id IS NOT NULL AND definition_revision IS NOT NULL AND
                 ((status = 'in_progress' AND lifecycle_stage IN ('analysis', 'prototype', 'validation'))
                  OR (status = 'researched' AND lifecycle_stage = 'acquired')))
             """
           )
  end
end
