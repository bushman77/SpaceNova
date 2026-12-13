defmodule SpaceNova.World.CompiledZoneTest do
  use ExUnit.Case, async: true
  alias SpaceNova.World.CompiledZone

  test "candidate loader checks both digests and never accepts a published manifest" do
    root = Path.join(System.tmp_dir!(), "compiled-zone-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(root) end)
    dir = Path.join(root, "systems/sol/earth/zones/gateway/revisions/0001")
    File.mkdir_p!(dir)
    archive = "fixture archive"
    digest = :crypto.hash(:sha256, archive)
    collision =
      <<"SNC1", 64::little-32, 0::little-signed-32, 0::little-signed-32,
        1::little-32, 1::little-32, 1::little-32, digest::binary,
        0::little-32, 1::little-32, 0::288>>
    descriptor = fn name, raw ->
      %{"file" => name, "bytes" => byte_size(raw),
        "sha256" => Base.encode16(:crypto.hash(:sha256, raw), case: :lower)}
    end
    manifest = %{
      "schema" => "spacenova.zone_candidate.v1", "status" => "candidate",
      "system" => "sol", "body" => "earth", "zone" => "gateway", "revision" => "0001",
      "region_id" => "sol:surface:earth:arrival_site", "coordinates" => "east_up_south_metres",
      "archive" => descriptor.("gateway.eqg", archive),
      "collision" => Map.put(descriptor.("collision.bin", collision), "format", "SNC1")
    }
    File.write!(Path.join(dir, "gateway.eqg"), archive)
    File.write!(Path.join(dir, "collision.bin"), collision)
    File.write!(Path.join(dir, "manifest.json"), Jason.encode!(manifest))
    load = fn -> CompiledZone.load(root, "sol", "earth", "gateway", "0001") end
    assert {:ok, %{manifest: %{"status" => "candidate"}}} = load.()
    File.write!(Path.join(dir, "gateway.eqg"), "changed archive")
    assert {:error, {:asset_integrity_failure, "gateway.eqg"}} = load.()
    File.write!(Path.join(dir, "gateway.eqg"), archive)
    File.write!(Path.join(dir, "manifest.json"), Jason.encode!(Map.put(manifest, "status", "published")))
    assert {:error, :invalid_candidate_manifest} = load.()
    assert {:error, :invalid_zone_address} =
      CompiledZone.load(root, "sol", "earth", "../gateway", "0001")
  end
end
