defmodule SpaceNova.Research.PlayerTechnology do
  @moduledoc """
  Technology knowledge one pilot has started or acquired.

  Rows are written once and completed once. Nothing deletes them: a catalog
  change must never silently revoke knowledge a pilot already holds, so a
  retired technology is tombstoned in the catalog instead.
  """
  use Ecto.Schema

  schema "player_technologies" do
    belongs_to :user, SpaceNova.Accounts.PlayerAccount, foreign_key: :user_id
    field :technology_id, :string
    field :status, :string
    field :started_at, :utc_datetime_usec
    field :researched_at, :utc_datetime_usec
    field :lifecycle_stage, :string
    field :facility_id, :string
    field :definition_revision, :string
    field :trial_proofs, :map, default: %{}
    timestamps(type: :utc_datetime_usec)
  end
end
