defmodule SpaceNova.World.EquipmentSettlementTest do
  use SpaceNova.DataCase, async: false
  import SpaceNova.AccountsFixtures
  alias Core.Capability.Requirements
  alias Core.Inventory.ItemDefinition
  alias Core.World.{CompiledCollision, CompiledSurface}
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.World.{PlacedEquipment, SurfaceEquipment}

  setup do
    old = CompiledSurface.current()
    catalog = Application.fetch_env(:core, :inventory_catalog)
    bindings = Application.fetch_env(:spacenova, :placeable_equipment)
    root = Path.join(System.tmp_dir!(), "placement-#{System.unique_integer([:positive])}")
    on_exit(fn ->
      File.rm_rf!(root)
      restore(:core, :inventory_catalog, catalog)
      restore(:spacenova, :placeable_equipment, bindings)
      if old, do: :persistent_term.put({CompiledSurface, :active}, old), else: CompiledSurface.clear()
    end)
    binding = candidate(root)
    item = %ItemDefinition{id: binding.item_id, name: "Test terminal", category: :equipment,
      mass_g: 100, volume_ml: 100, stack_limit: 2,
      requirements: %Requirements{id: binding.item_id, category: :equipment}}
    Application.put_env(:core, :inventory_catalog, [item])
    Application.put_env(:spacenova, :placeable_equipment, %{binding.item_id => binding})
    assert :ok = CompiledSurface.commission(flat_zone())
    pilot = player_account_fixture()
    {:ok, storage} = Inventory.provision(pilot.id, "personal", "personal", 1000, 1000)
    {:ok, {:granted, entry}} = Inventory.grant(pilot.id, storage.id, item.id, 2, "test-source")
    facts = %{user_id: pilot.id, connected: true, ground_supported: true, placement_allowed: true,
      region_id: "sol:surface:earth:arrival_site", surface_revision: CompiledSurface.id(),
      occupied_bounds: [], pilot: %{x: 0.0, z: 8.0}}
    %{pilot: pilot, storage: storage, entry: entry, binding: binding, facts: facts}
  end

  test "survey is read-only; settlement consumes once and persists transform", ctx do
    proposal = %{x: 2.0, z: 8.0, yaw: 0.0}
    assert {:ok, %{entries: [%{previewable: true, quantity: 2}]}} = SurfaceEquipment.inventory(ctx.pilot.id)
    assert {:ok, %{can_confirm: false, pose: %{x: 2.0}}} =
      SurfaceEquipment.preview(ctx.pilot.id, ctx.entry, proposal, ctx.facts)
    assert quantity(ctx) == 2
    assert {:ok, {:placed, placed}} = settle(ctx, proposal, "first")
    assert quantity(ctx) == 1
    assert placed.user_id == ctx.pilot.id
    assert placed.asset_key == ctx.binding.key
    assert Repo.get!(PlacedEquipment, placed.id).model_sha256 == ctx.binding.model_sha256
    assert {:ok, {:already_placed, same}} = settle(ctx, proposal, "first")
    assert same.id == placed.id
    assert {:error, :request_key_conflict} = settle(ctx, %{proposal | x: 3.0}, "first")
    assert {:error, :placement_blocked} = settle(ctx, proposal, "overlap")
    assert quantity(ctx) == 1
  end

  test "durable collision restores after clearing the compiled world", ctx do
    proposal = %{x: 2.0, z: 8.0, yaw: 0.0}
    assert {:ok, {:placed, placed}} = settle(ctx, proposal, "restore")
    CompiledSurface.clear()
    assert :ok = CompiledSurface.commission(flat_zone())
    assert CompiledSurface.valid?(2.0, 8.0)
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert Map.has_key?(CompiledSurface.equipment_bounds(), placed.id)
    assert {:ok, %{instances: [instance], surface_revision: revision}} =
      CompiledSurface.equipment_snapshot(CompiledSurface.id())
    assert revision == placed.surface_revision
    assert instance.id == placed.id
    assert instance.model_sha256 == placed.model_sha256
    assert instance.x == placed.x
    refute Map.has_key?(instance, :user_id)
    refute Map.has_key?(instance, :source_entry_id)
    assert {:error, _} = CompiledSurface.equipment_snapshot("wrong")
    refute CompiledSurface.valid?(2.0, 8.0)
    refute CompiledSurface.clear_step?(1.1, 8.0, 1.25, 8.0)
    assert quantity(ctx) == 1
    placed |> Ecto.Changeset.change(surface_revision: "wrong") |> Repo.update!()
    assert {:error, {:equipment_surface_revision_mismatch, id}} =
      SpaceNova.World.EquipmentRestoration.restore()
    assert id == placed.id
    refute CompiledSurface.valid?(2.0, 8.0)
  end

  test "arrival corridor cannot consume inventory", ctx do
    proposal = %{x: 0.0, z: 5.5, yaw: 0.0}
    assert {:error, :placement_blocked} = settle(ctx, proposal, "corridor")
    assert quantity(ctx) == 2
  end

  test "denied placement and changed asset identity cannot consume stock", ctx do
    proposal = %{x: 2.0, z: 8.0, yaw: 0.0}
    assert {:error, :placement_not_authorized} =
      settle(%{ctx | facts: %{ctx.facts | placement_allowed: false}}, proposal, "denied")
    binding = %{ctx.binding | model_sha256: String.duplicate("b", 64)}
    Application.put_env(:spacenova, :placeable_equipment, %{binding.item_id => binding})
    assert {:error, :equipment_revision_changed} =
      settle(%{ctx | binding: binding}, proposal, "changed")
    assert quantity(ctx) == 2
  end

  defp settle(ctx, proposal, request), do:
    Inventory.place_equipment(ctx.pilot.id, ctx.storage.id, ctx.entry, request, proposal, ctx.facts, ctx.binding)

  defp quantity(ctx) do
    {:ok, %{entries: entries}} = Inventory.snapshot(ctx.pilot.id, ctx.storage.id)
    Enum.sum(Enum.map(entries, & &1.quantity))
  end
  defp restore(app, key, {:ok, value}), do: Application.put_env(app, key, value)
  defp restore(app, key, :error), do: Application.delete_env(app, key)
  defp sha(data), do: Base.encode16(:crypto.hash(:sha256, data), case: :lower)

  defp candidate(root) do
    dir = Path.join(root, "equipment/test-terminal/revisions/0001")
    File.mkdir_p!(dir)
    json = Jason.encode!(%{
      "asset" => %{"version" => "2.0"},
      "meshes" => [%{"primitives" => [%{"attributes" => %{"POSITION" => 0}}]}],
      "accessors" => [%{"bufferView" => 0, "componentType" => 5126, "count" => 3, "type" => "VEC3"}],
      "buffers" => [%{"byteLength" => 36}], "bufferViews" => [%{"buffer" => 0, "byteLength" => 36}]
    })
    json = json <> String.duplicate(" ", rem(4 - rem(byte_size(json), 4), 4))
    bin = <<0::288>>
    total = 20 + byte_size(json) + 8 + byte_size(bin)
    glb = <<"glTF", 2::little-32, total::little-32, byte_size(json)::little-32, "JSON",
      json::binary, byte_size(bin)::little-32, "BIN", 0, bin::binary>>
    digest = sha(glb)
    manifest = Jason.encode!(%{
      "schema" => "ai3d.asset_export.v1", "asset_kind" => "industrial_equipment",
      "equipment_type" => "custom", "asset_id" => "test-terminal", "name" => "Test terminal",
      "format" => "glb", "model_file" => "test-terminal.glb",
      "glb_sha256" => digest, "glb_bytes" => byte_size(glb),
      "design_sha256" => String.duplicate("a", 64),
      "coordinate_convention" => "metres; Y up; ground origin; front +Z",
      "collision" => %{"shape" => "box", "center_m" => [0, 0.5, 0], "size_m" => [1, 1, 1]},
      "interaction" => %{"position_m" => [0, 0, 0.95], "radius_m" => 0.75},
      "world_placement_validated" => false})
    File.write!(Path.join(dir, "test-terminal.glb"), glb)
    File.write!(Path.join(dir, "test-terminal.asset.json"), manifest)
    %{item_id: "test_terminal", root: root, key: "test-terminal", revision: "0001",
      model_sha256: digest, manifest_sha256: sha(manifest)}
  end

  defp flat_zone do
    digest = :crypto.hash(:sha256, "placement fixture")
    points = [{-20.0, 0.0, -20.0}, {20.0, 0.0, -20.0}, {-20.0, 0.0, 20.0},
              {20.0, 0.0, 20.0}, {-20.0, 0.0, 20.0}, {20.0, 0.0, -20.0}]
    cell = for {x, y, z} <- points, into: <<>>, do: <<x::little-float-32, y::little-float-32, z::little-float-32>>
    data = <<"SNC1", 64::little-32, -1::little-signed-32, -1::little-signed-32,
      2::little-32, 2::little-32, 8::little-32, digest::binary,
      0::little-32, 2::little-32, 4::little-32, 6::little-32, 8::little-32,
      cell::binary, cell::binary, cell::binary, cell::binary>>
    {:ok, index} = CompiledCollision.decode(data, digest)
    %{manifest: %{"region_id" => "sol:surface:earth:arrival_site",
      "archive" => %{"sha256" => Base.encode16(digest, case: :lower)}}, collision: index}
  end
end
