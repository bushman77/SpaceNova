defmodule Core.World.GatewayBuildings do
  @moduledoc """
  Surveyed public entrances for the shipped Continental Gateway EQG. All four
  signed fronts face south (+Z). Coordinates are in east/up/south metres.
  """
  @sha "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"

  # Contact, door centre X, front/back Z, approach road Z, indoor post.
  # The Freight Depot has wider, taller loading doors.
  @sites [
    {"return_shuttle", -15.3175, -11.295, -11.425, -6.0, {-16.5, -15.5}},
    {"yard_supervisor", 11.0605, -11.2905, -11.4105, -6.0, {12.0, -15.5}},
    {"anika_rao", 11.0605, -38.336, -38.466, -33.0, {12.0, -42.5}},
    {"elias_mercer", -18.0, 20.7245, 20.5945, 25.0, {-18.0, 16.5}}
  ]

  def sites(@sha), do: @sites
  def sites(_), do: []

  # Match only faces made of corners of the paired sliding leaves. In
  # particular the reveal, sill, frame and adjacent wall stay solid.
  def panel?({x0, x1, z0, z1, y0, y1, _, _, _, _, _, _, _, _, _, _, _}, sites)
      when y0 >= 0.1999 and y1 <= 3.8401 and z1 - z0 < 0.131 do
    Enum.any?(sites, fn {id, x, front, back, _, _} ->
      {half, top} = if id == "yard_supervisor", do: {1.35, 3.84}, else: {0.97, 2.79}

      z0 >= back - 0.0001 and z1 <= front + 0.0001 and
        edge?(z0, back, front) and edge?(z1, back, front) and
        edge?(y0, 0.2, top) and edge?(y1, 0.2, top) and
        edge?(abs(x0 - x), 0.0, half) and edge?(abs(x1 - x), 0.0, half)
    end)
  end

  def panel?(_, _), do: false

  defp edge?(value, a, b), do: abs(value - a) < 0.0001 or abs(value - b) < 0.0001
end
