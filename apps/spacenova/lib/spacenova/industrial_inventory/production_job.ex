defmodule SpaceNova.IndustrialInventory.ProductionJob do
  use Ecto.Schema

  schema "industrial_production_jobs" do
    field :user_id, :integer
    field :input_id, :integer
    field :output_id, :integer
    field :recipe_id, :string
    field :recipe_revision, :string
    field :facility_id, :string
    field :request_key, :string
    field :status, :string
    field :result, :map, default: %{}
    field :settled_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end
end
