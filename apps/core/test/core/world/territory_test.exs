defmodule Core.World.TerritoryTest do
  use ExUnit.Case, async: true
  alias Core.World.Territory

  test "a console outside the settlement cannot claim protected land" do
    refute Territory.claimable?(Territory.bounds(79.9, 0), [])
    refute Territory.claimable?(Territory.bounds(80, 0), [])
    assert Territory.claimable?(Territory.bounds(80.01, 0), [])
    refute Territory.claimable?(Territory.bounds(252, 0), [])
  end

  test "overlap and complete containment check the whole plot" do
    plot = Territory.bounds(90, 0)
    refute Territory.claimable?(Territory.bounds(100, 0), [plot])
    assert Territory.claimable?(Territory.bounds(100.01, 0), [plot])
    assert Territory.contains?(plot, %{min_x: 86, max_x: 88, min_z: -1, max_z: 1})
    refute Territory.contains?(plot, %{min_x: 94, max_x: 96, min_z: -1, max_z: 1})
    refute Territory.supported?(plot, fn x, _ -> if x == 85, do: :error, else: {:ok, 0} end)
  end
end
