defmodule Core.World.Territory do
  @moduledoc """
  Continental Gateway land policy. The entire plot must clear existing and
  reserved settlement footprints, including their construction setbacks.
  """
  @claim_half 5.0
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

  def bounds(x, z), do: %{min_x: x - @claim_half, max_x: x + @claim_half,
    min_z: z - @claim_half, max_z: z + @claim_half}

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
    Enum.all?(for(i <- 0..10, j <- 0..10, do: {b.min_x + i, b.min_z + j}), fn {x, z} ->
      match?({:ok, y} when is_number(y), ground.(x, z))
    end)
  end

  def manifest, do: %{
    "collision" => %{"shape" => "box", "size_m" => [0.8, 1.2, 0.8]},
    "interaction" => %{"position_m" => [0, 0, 0.75], "radius_m" => 1.5}
  }
end
