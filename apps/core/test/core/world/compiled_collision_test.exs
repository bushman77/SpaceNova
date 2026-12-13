defmodule Core.World.CompiledCollisionTest do
  use ExUnit.Case, async: true
  alias Core.World.CompiledCollision

  defp tri(y) do
    <<0.0::little-float-32, y::little-float-32, 0.0::little-float-32,
      4.0::little-float-32, y::little-float-32, 0.0::little-float-32,
      0.0::little-float-32, y::little-float-32, 4.0::little-float-32>>
  end

  defp fixture(digest) do
    <<"SNC1", 64::little-32, 0::little-signed-32, 0::little-signed-32,
      1::little-32, 1::little-32, 2::little-32, digest::binary,
      0::little-32, 2::little-32, (tri(0.0))::binary, (tri(5.0))::binary>>
  end

  test "exact support candidates preserve multiple floor levels" do
    digest = :crypto.hash(:sha256, "zone")
    assert {:ok, index} = CompiledCollision.decode(fixture(digest), digest)
    assert {:ok, [0.0, 5.0]} = CompiledCollision.support_heights(index, 1, 1, -1, 6)
    assert {:ok, [0.0]} = CompiledCollision.support_heights(index, 1, 1, -1, 1)
    assert {:ok, []} = CompiledCollision.support_heights(index, 3, 3, -1, 6)
    assert {:ok, []} = CompiledCollision.support_heights(index, -1, 1, -1, 6)
  end

  test "rejects archive digest mismatch and truncated index" do
    digest = :crypto.hash(:sha256, "zone")
    raw = fixture(digest)
    assert {:error, :invalid_collision_header} = CompiledCollision.decode(raw, <<0::256>>)
    assert {:error, :invalid_collision_length} =
             CompiledCollision.decode(binary_part(raw, 0, byte_size(raw) - 1), digest)
  end
end
