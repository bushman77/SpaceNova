defmodule Core.World.Territory do
  @moduledoc """
  Continental Gateway land policy. The entire plot must clear existing and
  reserved settlement footprints, including their construction setbacks.
  """
  # Radius in whole 2 m cells on either side of the central console.
  @grid_radius 5
  def grid_radius, do: @grid_radius
  def grid_radius(row), do: Map.get(row, :grid_radius, @grid_radius)
  def valid_radius?(r), do: r in [2, @grid_radius]
  def cell_range, do: -@grid_radius..@grid_radius
  def storeys, do: 8
  # Upper bound on restorable records per claim: the sockets that can coexist on
  # one cell at one storey, across every cell and storey. Raised for fixtures.
  def max_pieces, do: storeys() * 8 * (2 * @grid_radius + 1) * (2 * @grid_radius + 1)

  @setback 15.0
  # Register planned NPC sites here before land opens for claims.
  @settlements [
    %{min_x: -60.0, max_x: 60.0, min_z: -60.0, max_z: 60.0}
  ]

  def half, do: Core.World.CompiledSurface.half()
  def console_relief, do: 1.25
  def protected_bounds, do: Enum.map(@settlements, &buffered/1)

  def buffered(b) do
    %{min_x: b.min_x - @setback, max_x: b.max_x + @setback,
      min_z: b.min_z - @setback, max_z: b.max_z + @setback}
  end

  def bounds(row), do: bounds(row.x, row.z, grid_radius(row))
  def bounds(x, z), do: bounds(x, z, @grid_radius)
  def bounds(x, z, radius) do
    half = 2 * radius + 1
    %{min_x: x - half, max_x: x + half, min_z: z - half, max_z: z + half}
  end

  def valid_bounds?(%{min_x: x0, max_x: x1, min_z: z0, max_z: z1})
      when is_number(x0) and is_number(x1) and is_number(z0) and is_number(z1),
    do: x0 >= -half() and x1 <= half() and z0 >= -half() and z1 <= half() and x0 < x1 and z0 < z1
  def valid_bounds?(_), do: false

  def contains?(a, b) do
    valid_bounds?(a) and valid_bounds?(b) and
      a.min_x <= b.min_x and a.max_x >= b.max_x and a.min_z <= b.min_z and a.max_z >= b.max_z
  end

  def overlaps?(a, b) do
    a.min_x <= b.max_x and a.max_x >= b.min_x and a.min_z <= b.max_z and a.max_z >= b.min_z
  end

  def claimable?(b, existing) do
    valid_bounds?(b) and Enum.all?(protected_bounds() ++ existing, &(not overlaps?(b, &1)))
  end

  def supported?(b, ground) do
    # A 1 m sample grid checks that the entire plot has ground. The console
    # itself still requires the stricter foundation and static collision check.
    steps = round(b.max_x - b.min_x)
    Enum.all?(0..steps, fn i ->
      Enum.all?(0..steps, fn j ->
        match?({:ok, y} when is_number(y), ground.(b.min_x + i, b.min_z + j))
      end)
    end)
  end

  def manifest, do: %{
    "collision" => %{"shape" => "box", "size_m" => [0.8, 1.2, 0.8]},
    "interaction" => %{"position_m" => [0, 0, 0.75], "radius_m" => 1.5}
  }
end
