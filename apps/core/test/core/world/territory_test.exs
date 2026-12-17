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

  test "columns keep one level and preserve legacy receipts alongside deeper cells" do
    alias Core.World.ClaimFoundation
    claim = %{x: 90.0, z: 0.0, foundation_top_y: 10.0, foundation_request_key: "centre",
      foundation_tiles: %{"1:0" => %{"blocks" => 2, "key" => "b"}, "2:0" => "old"}}
    assert {:ok, %{thickness_m: 4.0}} = ClaimFoundation.column(claim, {1, 0}, 8.5, 7.8, 0)
    assert {:ok, %{thickness_m: 6.0}} = ClaimFoundation.column(claim, {1, 0}, 5.0, 4.0, 0)
    assert {:error, :foundation_too_high} = ClaimFoundation.column(claim, {1, 0}, 5.0, 3.9, 0)
    assert {:error, :ground_above_floor} = ClaimFoundation.column(claim, {1, 0}, 10.1, 9.0, 0)
    assert {:error, :foundation_height_locked} = ClaimFoundation.column(claim, {1, 0}, 9.8, 9.0, 1)
    assert {:error, :invalid_foundation_height} = ClaimFoundation.column(claim, {0, 0}, 9.8, 9.0, 19)
    assert {:ok, [%{thickness_m: 4.0}, %{thickness_m: 2.0}]} = ClaimFoundation.extensions(claim)
    assert ClaimFoundation.receipt(claim, {1, 0}) == "b"
    assert ClaimFoundation.blocks(claim, {1, 0}) == 2
  end

  test "cleared footprints wait for time and occupants, and rebuilding cancels regrowth" do
    alias Core.World.ConstructionClearing
    b = Core.World.ClaimFoundation.bounds(90.0, 0.0)
    assert ConstructionClearing.covered?([b], 91.4, 0, 0.5)
    refute ConstructionClearing.covered?([b], 91.4, 1.4, 0.5)
    pending = ConstructionClearing.change([b], [], %{}, 0)
    assert ConstructionClearing.expire(pending, 59_999, []) == pending
    assert ConstructionClearing.expire(pending, 60_000, [b]) == pending
    assert ConstructionClearing.expire(pending, 60_000, []) == %{}
    assert ConstructionClearing.change([], [b], pending, 2000) == %{}
  end

  test "roof support, shared edges and access height are derived from the grid" do
    alias Core.World.{ClaimPiece, ConstructionBlueprints}
    claim = %{x: 90.0, z: 0.0, foundation_top_y: 1.0, foundation_request_key: "base",
      foundation_tiles: %{"1:0" => "side"}, pieces: %{}}
    terrain = %{ground: fn _, _ -> {:ok, 0.0} end}
    p = %{x: 92.0, z: 0.0, yaw: :math.pi()/2}
    {:ok, wall} = ConstructionBlueprints.fetch("granite_wall")
    {:ok, roof} = ConstructionBlueprints.fetch("granite_flat_roof")
    {:ok, stairs} = ConstructionBlueprints.fetch("granite_stairs")
    assert {:error, :piece_support_required} = ClaimPiece.project(claim, roof, p, terrain)
    assert {:ok, %{socket: "edge1"}, r} = ClaimPiece.project(claim, wall, p, terrain)
    built = %{claim | pieces: %{"1:0:edge1" => Map.put(r, "key", "one")}}
    assert {:ok, _, _} = ClaimPiece.project(built, roof, p, terrain)
    assert {:error, _} = ClaimPiece.project(built, wall, %{p | x: 90.0, yaw: -p.yaw}, terrain)
    assert {:ok, approach, _} = ClaimPiece.project(built, stairs, %{p | z: 2.0, yaw: 0.0}, terrain)
    assert_in_delta ClaimPiece.approach([approach], 92.0, 2.0), 0.5, 1.0e-6
  end
end
