defmodule SpaceNova.World.SurfaceGatheringTest do
  use SpaceNova.DataCase, async: false
  import SpaceNova.AccountsFixtures
  alias Core.World.{CompiledCollision, CompiledSurface}
  alias Core.Inventory.{Catalog, GroundsideMaterials}
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.World.SurfaceGathering

  @sha "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"

  defp triangle(points) do
    for {x, y, z} <- points, into: <<>> do
      <<x::little-float-32, y::little-float-32, z::little-float-32>>
    end
  end

  setup do
    previous = Application.get_env(:spacenova, :groundside_gathering_enabled)
    Application.put_env(:spacenova, :groundside_gathering_enabled, true)
    on_exit(fn ->
      CompiledSurface.clear()
      if is_nil(previous), do: Application.delete_env(:spacenova, :groundside_gathering_enabled),
        else: Application.put_env(:spacenova, :groundside_gathering_enabled, previous)
    end)

    # Synthetic flat floor with the expected revision for testing, not
    # verification of the real commissioned EQG geometry.
    digest = Base.decode16!(@sha, case: :lower)
    cell = triangle([{-128.0, 0.05, -128.0}, {128.0, 0.05, -128.0}, {-128.0, 0.05, 128.0}]) <>
      triangle([{128.0, 0.05, 128.0}, {-128.0, 0.05, 128.0}, {128.0, 0.05, -128.0}])
    offsets = for i <- 0..16, into: <<>>, do: <<(i*2)::little-32>>
    data = <<"SNC1", 64::little-32, -2::little-signed-32, -2::little-signed-32,
      4::little-32, 4::little-32, 32::little-32, digest::binary,
      offsets::binary, (:binary.copy(cell,16))::binary>>
    {:ok, index} = CompiledCollision.decode(data, digest)
    :ok = CompiledSurface.commission(%{
      manifest: %{"region_id" => "sol:surface:earth:arrival_site", "archive" => %{"sha256" => @sha}},
      collision: index,
      resource_habitats: %{
        {1,0} => [{"hab-v1-plant_fibre-1_0","plant_fibre",4,90.0,20.0}],
        {0,0} => [{"hab-v1-plant_fibre-0_0","plant_fibre",4,30.0,10.0}]
      }
    })
    :ok
  end

  defp facts(user_id, x, z) do
    %{user_id: user_id, connected: true, ground_supported: true,
      region_id: "sol:surface:earth:arrival_site", surface_revision: "eqg:" <> @sha,
      pilot: %{x: x, z: z}}
  end

  test "resource generations regenerate, replay safely and remain per pilot" do
    assert :ok = Catalog.validate(GroundsideMaterials.all())
    pilot = player_account_fixture()
    other = player_account_fixture()
    near = facts(pilot.id, 90.0, 20.0)
    assert {:ok, %{nodes: nodes}} = SurfaceGathering.snapshot(near)
    assert Enum.any?(nodes, &(&1.id == "hab-v1-plant_fibre-1_0"))
    assert {:ok, %{quantity: 4, already_collected: false}} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", 0)
    assert {:ok, %{quantity: 4, already_collected: true}} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", 0)
    assert {:ok, %{entries: [%{item_id: "plant_fibre", quantity: 4}]}} =
      Inventory.personal_snapshot(pilot.id)
    assert {:ok, %{nodes: remaining}} = SurfaceGathering.snapshot(near)
    refute Enum.any?(remaining, &(&1.id == "hab-v1-plant_fibre-1_0"))
    assert {:ok, %{nodes: other_nodes}} = SurfaceGathering.snapshot(facts(other.id, 90.0, 20.0))
    assert Enum.any?(other_nodes, &(&1.id == "hab-v1-plant_fibre-1_0"))
    assert {:ok, %{entries: []}} = Inventory.personal_snapshot(other.id)
    last = Inventory.resource_receipts(pilot.id)["hab-v1-plant_fibre-1_0"]
    assert {:error, :resource_regenerating} =
      SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", last.id)
    later = DateTime.add(DateTime.utc_now(), 61, :second)
    assert {:ok, %{nodes: respawned}} = SurfaceGathering.snapshot(near, later)
    node = Enum.find(respawned, &(&1.id == "hab-v1-plant_fibre-1_0"))
    assert node.generation > 0
    assert {:ok, %{already_collected: true}} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", 0, later)
    assert {:ok, %{already_collected: false}} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", node.generation, later)
    assert {:ok, %{entries: [%{item_id: "plant_fibre", quantity: 8}]}} =
      Inventory.personal_snapshot(pilot.id)
  end

  test "previously exhausted one-shot nodes become available without deleting receipts" do
    pilot = player_account_fixture()
    near = facts(pilot.id, 90.0, 20.0)
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)
    assert {:ok, {:granted, _}} =
      Inventory.grant(pilot.id, bag.id, "plant_fibre", 4, SurfaceGathering.source_key("hab-v1-plant_fibre-1_0"))
    later = DateTime.add(DateTime.utc_now(), 61, :second)
    assert {:ok, %{nodes: nodes}} = SurfaceGathering.snapshot(near, later)
    node = Enum.find(nodes, &(&1.id == "hab-v1-plant_fibre-1_0"))
    assert node.generation > 0
    assert {:ok, %{already_collected: false}} =
      SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", node.generation, later)
    assert {:ok, %{entries: [%{quantity: 8}]}} = Inventory.personal_snapshot(pilot.id)
  end

  test "distant, unknown, disconnected and disabled requests cannot grant" do
    pilot = player_account_fixture()
    near = facts(pilot.id, 90.0, 20.0)
    assert {:error, _} = SurfaceGathering.gather(facts(pilot.id, 0.0, 8.0), "hab-v1-plant_fibre-1_0", 0)
    assert {:error, _} = SurfaceGathering.gather(near, "invented", 0)
    assert {:error, _} = SurfaceGathering.gather(%{near | connected: false}, "hab-v1-plant_fibre-1_0", 0)
    assert {:error, _} = SurfaceGathering.gather(%{near | surface_revision: "wrong"}, "hab-v1-plant_fibre-1_0", 0)
    Application.put_env(:spacenova, :groundside_gathering_enabled, false)
    assert {:error, _} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", 0)
    assert {:ok, %{entries: []}} = Inventory.personal_snapshot(pilot.id)
  end

  test "settlement excludes natural resources and all old road nodes; salvage stays beyond it" do
    pilot = player_account_fixture()
    assert {:ok,%{nodes: nodes}} = SurfaceGathering.snapshot(facts(pilot.id,0.0,8.0))
    assert Enum.all?(nodes, &SurfaceGathering.outside_settlement?(&1.x,&1.z))
    refute Enum.any?(nodes, &(&1.id == "hab-v1-plant_fibre-0_0"))
    refute Enum.any?(nodes, &(&1.id in ["fibre-1","branch-1","granite-1"]))
    assert Enum.any?(nodes, &(&1.id == "scrap-1" and &1.x == 81.7 and &1.z == -23.4))
    assert {:error,_} = SurfaceGathering.gather(facts(pilot.id,-2.5,10.0),"fibre-1",0)
    assert {:error,_} = SurfaceGathering.gather(facts(pilot.id,30.0,10.0),"hab-v1-plant_fibre-0_0",0)
  end

  test "salvage is spread across separated perimeter patches without changing item grants" do
    pilot = player_account_fixture()
    assert {:ok,%{nodes: nodes}} = SurfaceGathering.snapshot(facts(pilot.id,85.0,-15.0))
    salvage = Enum.reject(nodes, &String.starts_with?(&1.id,"hab-v1-"))
    assert length(salvage) == 9
    assert Enum.frequencies_by(salvage,& &1.item_id) ==
      %{"scrap_metal"=>3,"polymer_scrap"=>2,"copper_wire"=>2,"salvaged_energy_cell"=>2}
    assert Enum.sum(Enum.map(salvage,& &1.quantity)) == 19
    assert Enum.any?(salvage,&(&1.z < -55))
    assert Enum.any?(salvage,&(&1.z > 15))
    assert length(Enum.uniq_by(salvage,& &1.x)) == 9
    for a <- salvage, b <- salvage, a.id != b.id do
      assert (a.x-b.x)*(a.x-b.x)+(a.z-b.z)*(a.z-b.z) >= 9.0
    end
  end

  test "capacity failure leaves the node available" do
    pilot = player_account_fixture()
    near = facts(pilot.id, 90.0, 20.0)
    assert {:ok, _} = Inventory.provision(pilot.id, "personal", "personal", 10, 10)
    assert {:error, _} = SurfaceGathering.gather(near, "hab-v1-plant_fibre-1_0", 0)
    assert {:ok, %{entries: []}} = Inventory.personal_snapshot(pilot.id)
    assert {:ok, %{nodes: nodes}} = SurfaceGathering.snapshot(near)
    assert Enum.any?(nodes, &(&1.id == "hab-v1-plant_fibre-1_0"))
  end
end
