defmodule SpaceNova.Skills.PlayerSkill do
  @moduledoc """
  One pilot's competency in one discipline.

  There is deliberately no row that describes a pilot overall. Competency is
  per discipline, and a pilot with no row for a discipline is untrained in it,
  which is a competency of zero rather than an absence.
  """
  use Ecto.Schema

  schema "player_skills" do
    belongs_to :user, SpaceNova.Accounts.PlayerAccount, foreign_key: :user_id
    field :discipline, :string
    field :level, :integer, default: 0
    field :practice_events, :integer, default: 0
    timestamps(type: :utc_datetime_usec)
  end
end
