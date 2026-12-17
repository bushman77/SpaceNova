defmodule SpaceNova.Repo.Migrations.ExpandClaimGrids do
  use Ecto.Migration

  def up do
    alter table(:territorial_claims) do
      add :grid_radius, :integer, null: false, default: 5
    end

    flush()

    # The only commissioned settlement (and all legacy equipment) lies
    # inside +/-75 m. Preserve both original plots on any expansion conflict.
    execute """
    UPDATE territorial_claims AS c SET grid_radius = 2
    WHERE abs(c.x) > 7989 OR abs(c.z) > 7989
       OR (abs(c.x) <= 86 AND abs(c.z) <= 86)
       OR EXISTS (
         SELECT 1 FROM territorial_claims AS other
         WHERE other.region_id = c.region_id AND other.id <> c.id
           AND abs(other.x - c.x) <= 22 AND abs(other.z - c.z) <= 22
       )
    """

    create constraint(:territorial_claims, :supported_claim_grid, check: "grid_radius IN (2, 5)")
  end

  def down do
    # Older servers cannot restore structures beyond the original five cells.
    execute """
    DO $$
    BEGIN
      IF EXISTS (
        SELECT 1 FROM territorial_claims c,
          LATERAL jsonb_object_keys(c.foundation_tiles || c.pieces) AS tile(k)
        WHERE split_part(k, ':', 1)::int NOT BETWEEN -2 AND 2
           OR split_part(k, ':', 2)::int NOT BETWEEN -2 AND 2
      ) THEN
        RAISE EXCEPTION 'Remove outlying construction before reducing claim size';
      END IF;
    END $$;
    """
    drop constraint(:territorial_claims, :supported_claim_grid)
    alter table(:territorial_claims) do
      remove :grid_radius
    end
  end
end
