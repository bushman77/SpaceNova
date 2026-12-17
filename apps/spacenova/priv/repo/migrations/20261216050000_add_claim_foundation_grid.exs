defmodule SpaceNova.Repo.Migrations.AddClaimFoundationGrid do
  use Ecto.Migration

  def change do
    alter table(:territorial_claims) do
      add :foundation_tiles, :map, null: false, default: %{}
    end
  end
end
