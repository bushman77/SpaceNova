defmodule Core.World.ClaimFoundation do
  @moduledoc """
  One grade-level starter slab centered on an existing claim. Only its top
  supports feet; the console remains the solid horizontal obstacle.
  The 0.25 m slab is partially embedded, exposing 0.15 m above high ground.
  """
  @thickness 0.25
  @rise 0.15
  def thickness, do: @thickness
  def rise, do: @rise
  def bounds(x, z), do: %{min_x: x - 1.0, max_x: x + 1.0, min_z: z - 1.0, max_z: z + 1.0}

  def descriptor(x, z, top), do: %{bounds: bounds(x, z), top_y: top, thickness_m: @thickness}

  def valid?(%{bounds: b, top_y: top, thickness_m: @thickness}, x, y, z)
      when is_number(top) and is_number(x) and is_number(y) and is_number(z) do
    b == bounds(x, z) and top >= y + 0.04 and top <= y + 0.26
  end
  def valid?(_, _, _, _), do: false

  def snapped?(%{x: x, z: z, yaw: yaw}, %{x: cx, z: cz}),
    do: x == cx and z == cz and yaw == 0.0
  def snapped?(_, _), do: false

  def support(rows, x, z) do
    Enum.find_value(rows, fn
      %{kind: "territorial_claim", foundation: %{bounds: b, top_y: top}} ->
        if x >= b.min_x and x <= b.max_x and z >= b.min_z and z <= b.max_z, do: top
      _ -> nil
    end)
  end
end
