defmodule SpaceNova.World.PlacedEquipment do
  use Ecto.Schema

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  schema "placed_equipment" do
    field :user_id, :integer
    field :inventory_id, :integer
    field :source_entry_id, Ecto.UUID
    field :request_key, :string
    field :item_id, :string
    field :condition, :integer
    field :asset_key, :string
    field :asset_revision, :string
    field :model_sha256, :string
    field :manifest_sha256, :string
    field :region_id, :string
    field :surface_revision, :string
    field :x, :float
    field :y, :float
    field :z, :float
    field :yaw, :float
    field :bounds, :map
    field :interaction, :map
    timestamps(type: :utc_datetime_usec)
  end
end
