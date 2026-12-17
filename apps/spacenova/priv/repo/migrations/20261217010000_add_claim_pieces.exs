defmodule SpaceNova.Repo.Migrations.AddClaimPieces do
  use Ecto.Migration
  def change do
    alter table(:territorial_claims) do
      add :pieces, :map, null: false, default: %{}
    end
  end
end
