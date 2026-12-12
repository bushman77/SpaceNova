defmodule Core.World.EarthTerrain do
  @moduledoc """
  Versioned Earth arrival terrain, in local metres.
  Global grid vertices and a fixed diagonal define the same triangular
  surface on Core and Three.js. Use the imported DEM grid when present;
  otherwise use the original fictional development terrain.
  """
  @step 10
  @max_grade 0.8
  @coverage_half_m 8_000
  def grid_step, do: @step

  def data_id, do: Core.World.EarthDem.id()
  def coverage_half_m, do: @coverage_half_m

  @doc "Local playable coverage; the DEM halo is reserved for mesh sampling."
  def covered?(x, z) when is_number(x) and is_number(z),
    do: abs(x) <= @coverage_half_m and abs(z) <= @coverage_half_m

  def covered?(_, _), do: false

  @doc "Authoritative local ground sample; outside coverage is not elevation."
  def sample(x, z) do
    if covered?(x, z), do: {:ok, height(x, z)}, else: {:error, :terrain_unavailable}
  end

  def vertex(x, z) do
    Core.World.EarthDem.map_sample(
      x,
      z,
      fn elevation ->
        # Grade the authored spaceport into the satellite-derived landscape.
        t = max(0.0, min(1.0, (max(abs(x), abs(z)) - 70.0) / 530.0))
        elevation * t * t * (3.0 - 2.0 * t)
      end,
      fn -> procedural_vertex(x, z) end
    )
  end

  def procedural_vertex(x, z) do
    # A level 140 m square around the return terminal, blended into rolling
    # foothills and longer ridgelines. All coordinates are region-local.
    t = max(0.0, min(1.0, (max(abs(x), abs(z)) - 70.0) / 330.0))
    blend = t * t * (3.0 - 2.0 * t)
    broad = 45.0 + 35.0 * :math.sin(x / 310.0) * :math.cos(z / 380.0)
    detail = 8.0 * :math.sin((x + z) / 63.0) + 5.0 * :math.cos((x - z) / 39.0)
    ridge = 220.0 * :math.exp(-:math.pow((z + 930.0 + 180.0 * :math.sin(x / 480.0)) / 260.0, 2))

    hill =
      95.0 *
        :math.exp(
          -(:math.pow((x - 520.0) / 280.0, 2) +
              :math.pow((z - 340.0) / 410.0, 2))
        )

    blend * (broad + detail + ridge + hill)
  end

  @doc "Exact height on the rendered triangle, not a second smooth surface."
  def height(x, z, sample \\ &vertex/2) when is_number(x) and is_number(z) do
    x0 = floor(x / @step) * @step
    z0 = floor(z / @step) * @step
    u = (x - x0) / @step
    v = (z - z0) / @step
    a = sample.(x0, z0)
    b = sample.(x0 + @step, z0)
    c = sample.(x0, z0 + @step)
    d = sample.(x0 + @step, z0 + @step)

    if u + v <= 1.0,
      do: a + u * (b - a) + v * (c - a),
      else: d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)
  end

  @doc "Ground movement cannot climb or descend overly steep grades."
  def walkable_step?(x, z, next_x, next_z) do
    with true <- Core.World.ZoneAccess.gateway_step?(x, z, next_x, next_z),
         {:ok, from_height} <- sample(x, z),
         {:ok, to_height} <- sample(next_x, next_z) do
      distance = :math.sqrt(:math.pow(next_x - x, 2) + :math.pow(next_z - z, 2))
      distance == 0.0 or abs(to_height - from_height) <= @max_grade * distance
    else
      _ -> false
    end
  end
end
