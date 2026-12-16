defmodule Core.World.ResourceCollisionTest do
  use ExUnit.Case, async: true
  alias Core.World.ResourceCollision

  test "swept circles block deposits, ignore loose stones and allow tangential movement" do
    rock = %{id: "rock", generation: 0, shape: "deposit", method: "cut",
      x: 0.0, z: 0.0, collision_radius: 0.95}
    loose = %{rock | id: "loose", shape: "loose_stone", method: "hand"}
    assert [collider] = ResourceCollision.from_nodes([rock, loose])
    refute ResourceCollision.clear?([collider], -1.4, 0.0, -1.22, 0.0)
    refute ResourceCollision.clear?([collider], 0.0, -2.0, 0.0, 2.0)
    assert ResourceCollision.clear?([collider], -1.4, 0.0, -1.4, 0.18)
    assert ResourceCollision.clear?([collider], -2.0, 1.26, 2.0, 1.26)
    assert [^collider] = ResourceCollision.remove([collider], "rock", 1)
    assert [] = ResourceCollision.remove([collider], "rock", 0)
  end

  test "an avatar caught by a respawn may leave but cannot move further inside" do
    collider = %{id: "rock", generation: 1, x: 0.0, z: 0.0, radius: 0.95}
    assert ResourceCollision.clear?([collider], 0.6, 0.0, 0.78, 0.0)
    refute ResourceCollision.clear?([collider], 0.6, 0.0, 0.42, 0.0)
    refute ResourceCollision.clear?([collider], 0.06, 0.0, -0.12, 0.0)
    assert ResourceCollision.clear?([collider], 0.0, 0.0, 0.18, 0.0)
  end
end
