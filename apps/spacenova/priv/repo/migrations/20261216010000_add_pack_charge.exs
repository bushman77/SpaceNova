defmodule SpaceNova.Repo.Migrations.AddPackCharge do
  use Ecto.Migration

  def change do
    alter table(:industrial_inventory_entries) do
      add :charge_j, :integer
    end

    create constraint(:industrial_inventory_entries, :industrial_entry_pack_charge,
      check: "charge_j IS NULL OR (item_id = 'basic_power_pack' AND quantity = 1 AND charge_j BETWEEN 0 AND 60000)")
  end
end
