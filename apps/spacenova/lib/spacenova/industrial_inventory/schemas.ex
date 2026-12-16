defmodule SpaceNova.IndustrialInventory.Storage do
  use Ecto.Schema

  schema "industrial_inventories" do
    field :user_id, :integer
    field :kind, :string
    field :anchor_id, :string
    field :mass_limit_g, :integer
    field :volume_limit_ml, :integer
    timestamps(type: :utc_datetime_usec)
  end
end

defmodule SpaceNova.IndustrialInventory.Stack do
  use Ecto.Schema

  @primary_key {:id, Ecto.UUID, autogenerate: false}
  schema "industrial_inventory_entries" do
    field :inventory_id, :integer
    field :item_id, :string
    field :quantity, :integer
    field :slot, :string
    field :condition, :integer, default: 10_000
    field :charge_j, :integer
    timestamps(type: :utc_datetime_usec)
  end
end

defmodule SpaceNova.IndustrialInventory.Grant do
  use Ecto.Schema

  schema "industrial_inventory_grants" do
    field :user_id, :integer
    field :source_key, :string
    field :entry_id, Ecto.UUID
    field :item_id, :string
    field :quantity, :integer
    timestamps(type: :utc_datetime_usec)
  end
end
