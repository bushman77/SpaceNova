defmodule SpaceNova.Repo.Migrations.CreatePlayerSkillsAndTechnologies do
  use Ecto.Migration

  # Per-pilot competency and acquired technology knowledge. Three tables rather
  # than columns on player_equipment: competency and knowledge are not items,
  # and the existing equipment row is a single JSON document whose shape the
  # ARCH-001 audit records as needing replacement rather than extension.
  #
  # Every grant is idempotent by unique index, so a duplicate event, a reconnect
  # or a repeated dialogue cannot award the same knowledge twice. There is no
  # revocation path by design: section 19 forbids a catalog change silently
  # taking back knowledge a pilot already holds.
  def change do
    create table(:player_skills) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :discipline, :string, null: false
      add :level, :integer, null: false, default: 0
      # Discipline-scoped record of having actually done this kind of work.
      # Never pooled, never spent, never transferable, and deliberately not
      # consumed by any advancement formula: section 18 defers the curve.
      add :practice_events, :bigint, null: false, default: 0
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:player_skills, [:user_id, :discipline])

    # A structural sanity bound, not a balance decision. The authoritative
    # ceiling is per discipline in Core.Skills.Catalog and is enforced in
    # application code; this only stops a wild value reaching the database.
    create constraint(:player_skills, :player_skills_level_bounded,
             check: "level >= 0 AND level <= 100"
           )

    create constraint(:player_skills, :player_skills_practice_non_negative,
             check: "practice_events >= 0"
           )

    create constraint(:player_skills, :player_skills_discipline_present,
             check: "length(trim(discipline)) > 0"
           )

    create table(:player_technologies) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :technology_id, :string, null: false
      add :status, :string, null: false
      add :started_at, :utc_datetime_usec, null: false
      add :researched_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:player_technologies, [:user_id, :technology_id])
    create index(:player_technologies, [:user_id, :status])

    create constraint(:player_technologies, :player_technologies_identity_present,
             check: "length(trim(technology_id)) > 0"
           )

    # Research either is in progress with no completion time, or is complete
    # with one that cannot precede the start. No third state exists.
    create constraint(:player_technologies, :player_technologies_status_valid,
             check: """
             (status = 'in_progress' AND researched_at IS NULL) OR
             (status = 'researched' AND researched_at IS NOT NULL
               AND researched_at >= started_at)
             """
           )

    # Discovery evidence: analyzed samples, recovered schematics, validated
    # prototypes, quest findings. Held by the pilot rather than by a technology,
    # because one sample can reveal several lines of research.
    create table(:player_discoveries) do
      add :user_id, references(:player_accounts, on_delete: :delete_all), null: false
      add :evidence_id, :string, null: false
      add :source, :string
      add :recorded_at, :utc_datetime_usec, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:player_discoveries, [:user_id, :evidence_id])

    create constraint(:player_discoveries, :player_discoveries_identity_present,
             check: "length(trim(evidence_id)) > 0"
           )
  end
end
