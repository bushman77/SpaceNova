defmodule Core.World.TerritoryTest do
  use ExUnit.Case, async: true
  alias Core.World.Territory

  test "a console outside the settlement cannot claim protected land" do
    refute Territory.claimable?(Territory.bounds(85.9, 0), [])
    refute Territory.claimable?(Territory.bounds(86, 0), [])
    assert Territory.claimable?(Territory.bounds(86.01, 0), [])
    assert Territory.claimable?(Territory.bounds(252, 0), [])
    assert Territory.claimable?(Territory.bounds(-7989, 7989), [])
    refute Territory.claimable?(Territory.bounds(-7989, 7989.05), [])
  end

  test "a planned settlement reserves a fifteen metre setback beyond its footprint" do
    reserve = Territory.buffered(%{min_x: 415, max_x: 485, min_z: 15, max_z: 85})
    refute Territory.claimable?(Territory.bounds(511, 50), [reserve])
    assert Territory.claimable?(Territory.bounds(511.05, 50), [reserve])
  end

  test "a distant console seats on the uphill edge and still requires a usable approach" do
    alias Core.World.EquipmentPlacement
    target = %{x: 640.0, z: 0.0, yaw: 0.0}
    pilot = %{x: 640.0, z: 2.5}
    terrain = %{half: Territory.half(), relief: Territory.console_relief(),
      ground: fn _, z -> {:ok, 25.0 - 0.7 * z} end, clear: fn _, _ -> true end}
    assert Territory.supported?(Territory.bounds(640, 0), terrain.ground)
    assert {:ok, pose} = EquipmentPlacement.validate(Territory.manifest(), target, pilot, [], terrain)
    assert_in_delta pose.y, 25.28, 0.0001
    cliff = %{terrain | ground: fn _, z -> {:ok, if(z > 0.6, do: 20.0, else: 25.0)} end}
    assert {:error, :placement_blocked} =
      EquipmentPlacement.validate(Territory.manifest(), target, pilot, [], cliff)
  end

  test "remote trunk clearing and recovery leave static collision in place" do
    alias Core.World.CompiledLocalIndex
    face = fn x ->
      for {a, y, z} <- [{x + 0.5, -0.5, 0.0}, {x + 0.35355, -0.5, 0.35355},
                         {x + 0.5, 3.0, 0.0}], into: <<>> do
        <<a::little-float-32, y::little-float-32, z::little-float-32>>
      end
    end
    base = %{min_x: 10, min_z: 0, nx: 1, nz: 1, cell: 64,
      offsets: <<0::little-32, 1::little-32>>, triangles: face.(642.0)}
    index = CompiledLocalIndex.build(Map.merge(base, %{without_trees: base,
      offsets: <<0::little-32, 2::little-32>>, triangles: base.triangles <> face.(640.0)}))
    clear = fn grid, x, survey ->
      CompiledLocalIndex.clear?(grid, x, x + 0.7, 0.0, 0.5, 0.2, 2.0, survey)
    end
    refute clear.(index, 640.0, false)
    assert clear.(index, 640.0, true)
    refute clear.(index, 642.0, true)
    area = %{min_x: 638.0, max_x: 639.8, min_z: -1.0, max_z: 1.0}
    cleared = CompiledLocalIndex.clear_footprints(index, [area])
    assert clear.(cleared, 640.0, false)
    refute clear.(cleared, 642.0, false)
    refute clear.(CompiledLocalIndex.clear_footprints(cleared, []), 640.0, false)
  end

  test "overlap and complete containment check the whole plot" do
    plot = Territory.bounds(90, 0)
    refute Territory.claimable?(Territory.bounds(112, 0), [plot])
    assert Territory.claimable?(Territory.bounds(112.01, 0), [plot])
    assert Territory.contains?(plot, %{min_x: 86, max_x: 88, min_z: -1, max_z: 1})
    refute Territory.contains?(plot, %{min_x: 100, max_x: 102, min_z: -1, max_z: 1})
    refute Territory.supported?(plot, fn x, _ -> if x == 101, do: :error, else: {:ok, 0} end)
  end

  test "all 121 cells restore and support walking, including the far corners" do
    alias Core.World.{ClaimFoundation, ClaimPiece, ConstructionBlueprints}

    cells = ClaimFoundation.grid()
    assert length(cells) == 121
    receipts = for cell <- cells, cell != {0, 0}, into: %{} do
      key = ClaimFoundation.key(cell)
      {key, "tile-" <> key}
    end
    claim = %{x: 90.0, z: 0.0, grid_radius: 5, foundation_top_y: 1.0,
      foundation_request_key: "centre", foundation_tiles: receipts, pieces: %{}}
    assert {:ok, tiles} = ClaimFoundation.extensions(claim)
    assert length(tiles) == 120
    row = %{x: 90.0, z: 0.0, grid_radius: 5, kind: "territorial_claim",
      foundation: ClaimFoundation.descriptor(90.0, 0.0, 1.0), foundation_tiles: tiles}
    assert ClaimFoundation.valid_extensions?(row)
    assert ClaimFoundation.support([row], 100.5, -10.5) == 1.0
    assert ClaimFoundation.support([row], 101.1, -10.5) == nil
    corner = %{x: 100.0, z: -10.0, yaw: 0.0}
    assert {:ok, {5, -5}} = ClaimFoundation.cell(corner, claim)
    assert {:error, :foundation_grid_required} = ClaimFoundation.cell(%{corner | x: 102.0}, claim)
    assert {:ok, door} = ConstructionBlueprints.fetch("granite_doorway")
    assert {:ok, %{i: 5, j: -5}, _} = ClaimPiece.project(claim, door, corner, %{})
    assert :ok = ClaimFoundation.removable(claim, {5, -5})

    small = %{claim | grid_radius: 2}
    assert length(ClaimFoundation.grid(small)) == 25
    assert {:error, :foundation_grid_required} = ClaimFoundation.cell(corner, small)
    assert {:error, :invalid_foundation_grid} = ClaimFoundation.extensions(small)
    refute ClaimFoundation.valid_extensions?(%{row | grid_radius: 2})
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

  test "an interior roof needs a continuous span even after restoring or removing a support" do
    alias Core.World.{ClaimPiece, ConstructionBlueprints}

    wall = fn i ->
      %{"i" => i, "j" => 0, "q" => 0, "id" => "granite_wall", "rise" => 0.0, "key" => "wall#{i}"}
    end

    claim = %{x: 90.0, z: 0.0, foundation_top_y: 1.0, foundation_request_key: "base",
      foundation_tiles: %{"-1:0" => "left", "1:0" => "middle", "2:0" => "right"},
      pieces: %{"-1:0:edge0" => wall.(-1), "2:0:edge0" => wall.(2)}}
    {:ok, roof} = ConstructionBlueprints.fetch("granite_flat_roof")
    assert {:ok, %{y: y}, record} =
      ClaimPiece.project(claim, roof, %{x: 90.0, z: 0.0, yaw: 0.0}, %{})
    assert_in_delta y, 3.4, 0.001
    pieces = Map.put(claim.pieces, "0:0:roof", Map.put(record, "key", "roof"))
    built = %{claim | pieces: pieces}
    assert {:ok, _} = ClaimPiece.restore(built)
    assert {:error, :piece_support_required} =
      ClaimPiece.restore(%{built | pieces: Map.delete(pieces, "-1:0:edge0")})
    assert {:error, :piece_support_required} =
      ClaimPiece.restore(%{built | foundation_tiles: Map.delete(built.foundation_tiles, "1:0")})
  end

  test "a storage crate carries its own identity and stands on a supporting cell" do
    alias Core.World.{ClaimPiece, ConstructionBlueprints}

    {:ok, crate} = ConstructionBlueprints.fetch("granite_crate")
    {:ok, wall} = ConstructionBlueprints.fetch("granite_wall")
    assert {:ok, 500_000, 500_000} = ConstructionBlueprints.capacity(crate)
    assert {:error, :not_a_container} = ConstructionBlueprints.capacity(wall)

    claim = %{x: 90.0, z: 0.0, foundation_top_y: 1.0, foundation_request_key: "centre",
      foundation_tiles: %{"1:0" => "tile"}, pieces: %{}}
    one = "11111111-1111-4111-8111-111111111111"
    two = "22222222-2222-4222-8222-222222222222"
    at = fn i, container -> %{x: 90.0 + 2 * i, z: 0.0, yaw: 0.0, container: container} end

    # The crate rests on the cell that supports it and blocks movement.
    assert {:ok, %{y: y, height: 1.0, solid: [_], container: ^one}, record} =
      ClaimPiece.project(claim, crate, at.(1, one), %{})
    assert_in_delta y, 1.0, 1.0e-6
    assert record["container"] == one

    # Identity is minted per placement, so a rebuilt crate is never the old one.
    assert {:ok, _, %{"container" => ^two}} = ClaimPiece.project(claim, crate, at.(1, two), %{})

    stored = Map.put(record, "key", "crate")
    built = %{claim | pieces: %{"1:0:fixture" => stored}}
    assert {:ok, [%{container: ^one}]} = ClaimPiece.restore(built)

    # A container with no identity, and an identity on a piece that is not a
    # container, must both refuse to restore rather than load anonymously.
    assert {:error, :piece_support_required} =
      ClaimPiece.restore(%{built | pieces: %{"1:0:fixture" => Map.delete(stored, "container")}})
    assert {:error, :piece_support_required} =
      ClaimPiece.restore(%{built | pieces: %{"1:0:edge0" =>
        %{"i" => 1, "j" => 0, "q" => 0, "id" => "granite_wall", "rise" => 0.0,
          "key" => "wall", "container" => one}}})

    # The console cell is already occupied, and an unsupported cell cannot hold
    # a crate however the claim is reloaded.
    assert {:error, _} = ClaimPiece.project(claim, crate, at.(0, one), %{})
    assert {:error, :piece_support_required} =
      ClaimPiece.restore(%{built | foundation_tiles: %{}})
  end

  test "demolition recovers three quarters of the build cost and never nothing" do
    alias Core.World.{ClaimPiece, ConstructionBlueprints}

    assert ClaimPiece.refund(6) == 4
    assert ClaimPiece.refund(4) == 3
    assert ClaimPiece.refund(8) == 6
    assert ClaimPiece.refund(10) == 7
    # The cheapest piece still returns a single block rather than rounding away.
    assert ClaimPiece.refund(1) == 1

    # No blueprint may ever be torn down for more granite than it consumed,
    # at any storey, or rebuilding would mint material.
    for blueprint <- ConstructionBlueprints.all(),
        level <- 0..(Core.World.Territory.storeys() - 1) do
      cost = ClaimPiece.cost(blueprint, level)
      refund = ClaimPiece.refund(cost)
      assert refund >= 1
      assert refund <= cost
    end
  end
end
