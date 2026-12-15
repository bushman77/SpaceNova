defmodule SpaceNova.World.EquipmentAssetTest do
  use ExUnit.Case, async: true

  alias SpaceNova.World.EquipmentAsset

  setup do
    root = Path.join(System.tmp_dir!(), "equipment-#{System.unique_integer([:positive])}")
    dir = Path.join(root, "equipment/territorial-claim/revisions/0001")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(root) end)

    doc = %{
      "asset" => %{"version" => "2.0"},
      "meshes" => [%{"primitives" => [%{"attributes" => %{"POSITION" => 0}}]}],
      "accessors" => [%{"bufferView" => 0, "componentType" => 5126, "count" => 3, "type" => "VEC3"}],
      "buffers" => [%{"byteLength" => 36}],
      "bufferViews" => [%{"buffer" => 0, "byteLength" => 36}]
    }

    bytes = glb(doc)
    manifest = manifest(bytes)
    write_candidate(dir, manifest, bytes)
    %{root: root, dir: dir, doc: doc, manifest: manifest, bytes: bytes}
  end

  test "keeps the game key distinct from the source export id", ctx do
    assert {:ok, asset} = load(ctx.root)
    assert asset.key == "territorial-claim"
    assert asset.source_asset_id == "equipment-bea685fa"
    assert asset.status == :candidate
    assert asset.model_bytes == ctx.bytes
    refute asset.textured?
  end

  test "rejects changed bytes, ambiguous manifests and bad paths", ctx do
    File.write!(Path.join(ctx.dir, "equipment-bea685fa.glb"), ctx.bytes <> "x")
    assert {:error, _} = load(ctx.root)
    write_candidate(ctx.dir, ctx.manifest, ctx.bytes)
    File.write!(Path.join(ctx.dir, "another.asset.json"), "{}")
    assert {:error, :expected_one_asset_manifest} = load(ctx.root)
    assert {:error, :invalid_equipment_address} = EquipmentAsset.load(ctx.root, "../bad", "0001")
    assert {:error, :invalid_equipment_address} = EquipmentAsset.load(ctx.root, "claim", "0000")
  end

  test "rejects an incorrect binary chunk type even with matching checksum", ctx do
    bytes = :binary.replace(ctx.bytes, <<"BIN", 0>>, <<"BIN", 1>>)
    write_candidate(ctx.dir, manifest(bytes), bytes)
    assert {:error, :invalid_or_external_glb} = load(ctx.root)
  end

  test "rejects external resources even when the checksum matches", ctx do
    bytes = glb(Map.put(ctx.doc, "images", [%{"uri" => "outside.png"}]))
    write_candidate(ctx.dir, manifest(bytes), bytes)
    assert {:error, :invalid_or_external_glb} = load(ctx.root)
  end

  test "rejects invalid collision metadata and placement assertions", ctx do
    for change <- [
          %{"world_placement_validated" => true},
          %{"model_file" => "../outside.glb"},
          %{"collision" => %{"shape" => "box", "center_m" => [0, 1, 0], "size_m" => [1, 1, 1]}}
        ] do
      write_candidate(ctx.dir, Map.merge(ctx.manifest, change), ctx.bytes)
      assert {:error, _} = load(ctx.root)
    end
  end

  defp load(root), do: EquipmentAsset.load(root, "territorial-claim", "0001")

  defp glb(doc) do
    json = Jason.encode!(doc)
    json = json <> String.duplicate(" ", rem(4 - rem(byte_size(json), 4), 4))
    bin = <<0::288>>
    total = 20 + byte_size(json) + 8 + byte_size(bin)
    <<"glTF", 2::little-32, total::little-32, byte_size(json)::little-32, "JSON",
      json::binary, byte_size(bin)::little-32, "BIN", 0, bin::binary>>
  end

  defp manifest(bytes) do
    %{
      "schema" => "ai3d.asset_export.v1",
      "asset_kind" => "industrial_equipment",
      "equipment_type" => "custom",
      "asset_id" => "equipment-bea685fa",
      "name" => "New equipment",
      "format" => "glb",
      "model_file" => "equipment-bea685fa.glb",
      "glb_sha256" => Base.encode16(:crypto.hash(:sha256, bytes), case: :lower),
      "glb_bytes" => byte_size(bytes),
      "design_sha256" => String.duplicate("a", 64),
      "coordinate_convention" => "metres; Y up; ground origin; front +Z",
      "collision" => %{"shape" => "box", "center_m" => [0, 0.5, 0], "size_m" => [1, 1, 1]},
      "interaction" => %{"position_m" => [0, 0, 0.95], "radius_m" => 0.75},
      "world_placement_validated" => false
    }
  end

  defp write_candidate(dir, manifest, bytes) do
    File.write!(Path.join(dir, "equipment-bea685fa.asset.json"), Jason.encode!(manifest))
    File.write!(Path.join(dir, "equipment-bea685fa.glb"), bytes)
  end
end
