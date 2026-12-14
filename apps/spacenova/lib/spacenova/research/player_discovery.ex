defmodule SpaceNova.Research.PlayerDiscovery do
  @moduledoc """
  One piece of discovery evidence a pilot holds.

  Evidence belongs to the pilot rather than to a technology, because a single
  analyzed sample can reveal more than one line of research. Grants are
  idempotent: recording the same evidence twice is not an error and does not
  produce a second row.
  """
  use Ecto.Schema

  schema "player_discoveries" do
    belongs_to :user, SpaceNova.Accounts.PlayerAccount, foreign_key: :user_id
    field :evidence_id, :string
    field :source, :string
    field :recorded_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end
end
