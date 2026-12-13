defmodule SpaceNova.Quest.Instance do
  @moduledoc "Durable once-only personal mission instance; written by Quest.Persistence."
  use Ecto.Schema

  schema "quest_instances" do
    belongs_to :user, SpaceNova.Accounts.PlayerAccount, foreign_key: :user_id
    field :mission_id, :string
    field :revision, :integer
    field :status, :string
    field :scope_kind, :string
    field :scope_id, :string
    field :data, :map
    field :accepted_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end
end
