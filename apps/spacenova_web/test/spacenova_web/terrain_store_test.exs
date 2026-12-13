defmodule SpaceNovaWeb.TerrainStoreTest do
  use ExUnit.Case, async: true

  alias Core.World.TerrainPacks
  alias SpaceNovaWeb.TerrainStore

  defp store do
    data = :binary.copy(<<-100::little-signed-integer-size(32)>>, 1089)

    %TerrainPacks{
      revision: "fixture",
      datum: "EGM2008",
      max_level: 0,
      bytes: byte_size(data),
      packs: %{{0, "px"} => data}
    }
  end

  test "unconfigured supervised store returns unavailable without loading disk" do
    pid = start_supervised!({TerrainStore, directory: nil, name: :terrain_store_test_disabled})
    assert {:error, :terrain_unavailable} = TerrainStore.request(%{"op" => "info"}, pid)
  end

  test "info and tile data are versioned and encoded for JSON transport" do
    snapshot = store()

    assert {:ok, %{revision: "fixture", side: 33, max_tiles: 8}} =
             TerrainStore.response(snapshot, %{"op" => "info"})

    key = ["px", 0, 0, 0]
    payload = %{"op" => "tiles", "revision" => "fixture", "keys" => [key]}

    assert {:ok, %{revision: "fixture", tiles: [%{key: ^key, samples: encoded}]}} =
             TerrainStore.response(snapshot, payload)

    assert Base.decode64!(encoded) == snapshot.packs[{0, "px"}]
  end

  test "invalid, duplicate, oversized and stale requests fail closed" do
    snapshot = store()
    key = ["px", 0, 0, 0]

    for keys <- [
          [],
          List.duplicate(key, 9),
          [key, key],
          [["px", 0, 1, 0]],
          [["bad", 0, 0, 0]],
          [["px", 999, 0, 0]],
          [nil]
        ] do
      assert {:error, :invalid_terrain_request} =
               TerrainStore.response(snapshot, %{
                 "op" => "tiles",
                 "revision" => "fixture",
                 "keys" => keys
               })
    end

    assert {:error, :terrain_revision_mismatch} =
             TerrainStore.response(snapshot, %{
               "op" => "tiles",
               "revision" => "old",
               "keys" => [key]
             })

    assert {:error, :terrain_unavailable} =
             TerrainStore.response(snapshot, %{
               "op" => "tiles",
               "revision" => "fixture",
               "keys" => [["nx", 0, 0, 0]]
             })
  end
end
