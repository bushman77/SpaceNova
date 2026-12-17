defmodule SpaceNova.Repo.Migrations.AddClaimFoundations do
  use Ecto.Migration

  def change do
    alter table(:territorial_claims) do
      add :foundation_top_y, :float
      add :foundation_request_key, :string
    end

    create constraint(:territorial_claims, :claim_foundation_complete,
      check: "(foundation_top_y IS NULL) = (foundation_request_key IS NULL)")
  end
end
