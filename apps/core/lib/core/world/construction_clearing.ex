defmodule Core.World.ConstructionClearing do
  @moduledoc """
  Surface objects hidden by installed pieces and recently vacated footprints.
  The static EQG stays immutable. The map publishes changes with its normal
  equipment snapshots, including the delayed return of vegetation.
  """
  alias Core.World.ClaimFoundation
  @delay_ms 60_000

  def footprints(rows) do
    Enum.flat_map(rows, fn
      %{kind: "territorial_claim"} = row ->
        approaches = for %{socket: "access", bounds: b} <- Map.get(row, :pieces, []), do: b
        [row.bounds | approaches ++ Enum.map(ClaimFoundation.surfaces(row), & &1.bounds)]
      _ -> []
    end)
  end

  def covered?(areas, x, z, radius) do
    Enum.any?(areas, fn b ->
      dx = max(0, max(b.min_x - x, x - b.max_x))
      dz = max(0, max(b.min_z - z, z - b.max_z))
      dx * dx + dz * dz <= radius * radius
    end)
  end

  def change(previous, current, pending, now) do
    active = MapSet.new(current)
    pending = Map.drop(pending, current)
    Enum.reduce(previous, pending, fn b, acc ->
      if MapSet.member?(active, b), do: acc, else: Map.put(acc, b, now + @delay_ms)
    end)
  end

  def expire(pending, now, occupants) do
    Map.reject(pending, fn {b, deadline} ->
      now >= deadline and not Enum.any?(occupants, fn o ->
        # Include the maximum trunk diameter around the former footprint.
        o.max_x >= b.min_x - 2 and o.min_x <= b.max_x + 2 and
          o.max_z >= b.min_z - 2 and o.min_z <= b.max_z + 2
      end)
    end)
  end
end
