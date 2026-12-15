defmodule Core.World.EquipmentPlacementTest do
  use ExUnit.Case, async: true

  alias Core.World.EquipmentPlacement

  @asset %{
    "collision" => %{"size_m" => [1.0, 1.0, 2.0]},
    "interaction" => %{"position_m" => [0.0, 0.0, 1.2], "radius_m" => 0.75}
  }
  @pilot %{x: 0.0, z: 0.0}

  defp flat, do: %{ground: fn _, _ -> {:ok, 0.0} end, clear: fn _, _ -> true end}

  test "rotates both collision envelope and interaction point, deriving height from terrain" do
    proposal = %{x: 2.0, z: 0.0, yaw: :math.pi() / 2, y: 900}
    assert {:ok, pose} = EquipmentPlacement.validate(@asset, proposal, @pilot, [], flat())
    assert pose.y == 0.0
    assert_in_delta pose.bounds.min_x, 1.0, 1.0e-8
    assert_in_delta pose.bounds.max_z, 0.5, 1.0e-8
    assert_in_delta pose.interaction.x, 3.2, 1.0e-8
    assert_in_delta pose.interaction.z, 0.0, 1.0e-8
  end

  test "rejects overlap, pilot obstruction, remote placement and static collision" do
    proposal = %{x: 2.0, z: 0.0, yaw: 0.0}
    blocker = %{min_x: 2.0, max_x: 3.0, min_z: -1.0, max_z: 1.0}
    assert {:error, _} = EquipmentPlacement.validate(@asset, proposal, @pilot, [blocker], flat())
    assert {:error, _} = EquipmentPlacement.validate(@asset, %{proposal | x: 0.0}, @pilot, [], flat())
    assert {:error, _} = EquipmentPlacement.validate(@asset, %{proposal | x: 20.0}, @pilot, [], flat())
    assert {:error, _} = EquipmentPlacement.validate(@asset, proposal, @pilot, [], %{flat() | clear: fn _, _ -> false end})
  end

  test "rejects missing and uneven ground" do
    proposal = %{x: 2.0, z: 0.0, yaw: 0.0}
    assert {:error, :unsupported_ground} =
             EquipmentPlacement.validate(@asset, proposal, @pilot, [], %{flat() | ground: fn _, _ -> {:error, :missing} end})

    assert {:error, :uneven_foundation} =
             EquipmentPlacement.validate(@asset, proposal, @pilot, [], %{flat() | ground: fn x, _ -> {:ok, x} end})
  end
end
