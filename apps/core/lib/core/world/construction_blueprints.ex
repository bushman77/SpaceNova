defmodule Core.World.ConstructionBlueprints do
  @moduledoc "Researchable granite pieces for the eight-storey claim grid."
  @technology "construction.basic_masonry"
  @blueprints [
    %{id: "granite_foundation", name: "Granite foundation", size_m: [2.0, 2.0, 2.0],
      shape: "foundation", group: "Foundations", socket: "foundation", granite: 6},
    %{id: "granite_wall", name: "Granite wall", size_m: [2.0, 2.4, 0.2],
      shape: "wall", group: "Walls", socket: "edge", granite: 4},
    %{id: "granite_doorway", name: "Granite doorway", size_m: [2.0, 2.4, 0.2],
      shape: "doorway", group: "Openings", socket: "edge", granite: 5},
    %{id: "granite_window", name: "Granite window", size_m: [2.0, 2.4, 0.2],
      shape: "window", group: "Openings", socket: "edge", granite: 3},
    %{id: "granite_wide_passage", name: "Granite wide passage", size_m: [2.0, 2.4, 0.2],
      shape: "wide_passage", group: "Openings", socket: "edge", granite: 4},
    %{id: "granite_half_wall", name: "Granite half wall", size_m: [2.0, 1.2, 0.2],
      shape: "half_wall", group: "Walls", socket: "edge", granite: 2},
    %{id: "granite_slit_wall", name: "Granite slit wall", size_m: [2.0, 2.4, 0.2],
      shape: "slit_wall", group: "Walls", socket: "edge", granite: 4},
    %{id: "granite_railing", name: "Granite railing", size_m: [2.0, 1.0, 0.14],
      shape: "railing", group: "Walls", socket: "edge", granite: 2},
    %{id: "granite_column", name: "Granite column", size_m: [0.46, 2.4, 0.46],
      shape: "column", group: "Supports", socket: "post", granite: 3},
    %{id: "granite_pillar", name: "Granite pillar", size_m: [0.62, 2.4, 0.62],
      shape: "pillar", group: "Supports", socket: "post", granite: 4},
    %{id: "granite_floor", name: "Granite floor", size_m: [2.0, 0.05, 2.0],
      shape: "floor", group: "Floors", socket: "floor", granite: 2},
    %{id: "granite_triangle_floor", name: "Granite triangle floor", size_m: [2.0, 0.05, 2.0],
      shape: "triangle_floor", group: "Floors", socket: "floor", granite: 1},
    %{id: "granite_round_floor", name: "Granite round floor", size_m: [2.0, 0.05, 2.0],
      shape: "round_floor", group: "Floors", socket: "floor", granite: 2},
    %{id: "granite_flat_roof", name: "Granite flat roof", size_m: [2.0, 0.16, 2.0],
      shape: "flat_roof", group: "Roofs", socket: "roof", granite: 3},
    %{id: "granite_pitched_roof", name: "Granite pitched roof", size_m: [2.0, 0.8, 2.0],
      shape: "pitched_roof", group: "Roofs", socket: "roof", granite: 4},
    %{id: "granite_sloped_roof", name: "Granite sloped roof", size_m: [2.0, 1.0, 2.0],
      shape: "sloped_roof", group: "Roofs", socket: "roof", granite: 4},
    %{id: "granite_corner_roof", name: "Granite corner roof", size_m: [2.0, 1.0, 2.0],
      shape: "corner_roof", group: "Roofs", socket: "roof", granite: 3},
    %{id: "granite_pyramid_roof", name: "Granite pyramid roof", size_m: [2.0, 0.9, 2.0],
      shape: "pyramid_roof", group: "Roofs", socket: "roof", granite: 4},
    %{id: "granite_deck", name: "Reinforced deck", size_m: [2.0, 0.16, 2.0],
      shape: "deck", group: "Floors", socket: "roof", granite: 8},
    %{id: "granite_flight", name: "Storey stairs", size_m: [2.0, 2.56, 2.0],
      shape: "flight", group: "Access", socket: "flight", granite: 10},
    %{id: "granite_stairs", name: "Granite stairs", size_m: [2.0, 2.0, 2.0],
      shape: "stairs", group: "Access", socket: "access", granite: 4},
    %{id: "granite_ramp", name: "Granite ramp", size_m: [2.0, 2.0, 2.0],
      shape: "ramp", group: "Access", socket: "access", granite: 4},
    # Capacity is server-owned and read from here, never from client input.
    # A crate holds five times a pilot's pack by mass and volume.
    %{id: "granite_crate", name: "Granite storage crate", size_m: [1.2, 1.0, 1.2],
      shape: "crate", group: "Storage", socket: "fixture", granite: 6,
      mass_limit_g: 500_000, volume_limit_ml: 500_000}
  ]
  def technology, do: @technology
  def all, do: @blueprints
  def fetch(id) do
    case Enum.find(@blueprints, &(&1.id == id)) do
      nil -> {:error, :unknown_blueprint}
      item -> {:ok, item}
    end
  end
  @doc "Server-owned storage limits for a container blueprint."
  def capacity(%{mass_limit_g: mass, volume_limit_ml: volume}), do: {:ok, mass, volume}
  def capacity(_), do: {:error, :not_a_container}

  def manifest(blueprint) do
    %{"collision" => %{"size_m" => blueprint.size_m},
      "interaction" => %{"position_m" => [0.0, 0.0, 0.0], "radius_m" => 1.0}}
  end
end
