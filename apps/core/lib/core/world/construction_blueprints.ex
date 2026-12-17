defmodule Core.World.ConstructionBlueprints do
  @moduledoc """
  First three masonry designs. The initial claim-centred foundation is
  commissioned as walking support; other shapes remain survey envelopes.
  """
  @technology "construction.basic_masonry"
  @blueprints [
    %{id: "granite_foundation", name: "Granite foundation", size_m: [2.0, 0.25, 2.0],
      shape: "foundation", granite: 6},
    %{id: "granite_wall", name: "Granite wall", size_m: [2.0, 1.8, 0.28],
      shape: "wall", granite: 4},
    %{id: "granite_doorway", name: "Granite doorway", size_m: [2.0, 1.95, 0.28],
      shape: "doorway", granite: 5}
  ]
  def technology, do: @technology
  def all, do: @blueprints
  def fetch(id) do
    case Enum.find(@blueprints, &(&1.id == id)) do
      nil -> {:error, :unknown_blueprint}
      item -> {:ok, item}
    end
  end
  def manifest(blueprint) do
    %{"collision" => %{"size_m" => blueprint.size_m},
      "interaction" => %{"position_m" => [0.0, 0.0, 0.0], "radius_m" => 1.0}}
  end
end
