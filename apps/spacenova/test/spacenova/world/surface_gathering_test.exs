defmodule SpaceNova.World.SurfaceGatheringTest do
  use SpaceNova.DataCase, async: false
  import SpaceNova.AccountsFixtures
  alias Core.World.{CompiledCollision, CompiledSurface}
  alias Core.Inventory.{Catalog, GroundsideMaterials}
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.World.SurfaceGathering
  alias SpaceNova.Story.Gateway
  alias Core.World.StationAttendants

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
        {1,0} => [{"hab-v1-plant_fibre-1_0","plant_fibre",4,90.0,20.0},
          {"hab-v1-granite-1_0","granite",12,90.0,16.0}],
        {0,0} => [{"hab-v1-plant_fibre-0_0","plant_fibre",4,30.0,10.0}],
        {2,1} => [{"hab-v1-loose_granite-2_1","granite",1,105.0,55.0}]
      }
    })
    :ok
  end

  defp facts(user_id, x, z) do
    %{user_id: user_id, connected: true, ground_supported: true,
      region_id: "sol:surface:earth:arrival_site", surface_revision: "eqg:" <> @sha,
      pilot: %{x: x, z: z, yaw: 0.0, pitch: -0.3}}
  end

  @arrival "sol:surface:earth:arrival_site"

  defp greeting(id) do
    post = Enum.find(StationAttendants.public(@arrival), &(&1.id == id))
    {:ok, reply} = StationAttendants.talk(@arrival, post, %{}, id, "greeting")
    reply
  end

  defp select_job(pilot, id, topic) do
    contact = greeting(id)
    offer = Gateway.offer(Gateway.dialogue(pilot, contact))
    assert offer == {id, topic}
    assert {:ok, reply} = Gateway.action(pilot, contact, topic, offer)
    reply
  end

  test "Gateway offers require a checked contact and respect the playtest gate" do
    pilot = player_account_fixture().id
    posts = StationAttendants.public(@arrival)
    assert Enum.map(posts, & &1.id) == ~w(return_shuttle yard_supervisor anika_rao elias_mercer)
    [shuttle, yard, anika, elias] = posts
    assert Enum.map([shuttle, yard, anika, elias], &{&1.x, &1.z}) ==
             [{-16.5, -15.5}, {12.0, -15.5}, {12.0, -42.5}, {-18.0, 16.5}]

    for post <- posts do
      assert post.talk_radius == 2.5
      assert {:error, :station_attendant_out_of_range} =
               StationAttendants.talk(@arrival, Core.World.EarthArrival.arrival(), %{}, post.id, "greeting")

      assert {:ok, _} =
               StationAttendants.talk(@arrival, %{post | z: post.z + 2.5}, %{}, post.id, "greeting")
    end

    assert {:error, :station_attendant_out_of_range} =
             StationAttendants.talk(@arrival, %{shuttle | z: -10.0}, %{}, shuttle.id, "return_orbit")

    assert_in_delta yard.ground_y, 0.05, 0.0001

    assert {:error, :station_attendant_out_of_range} =
             StationAttendants.talk(@arrival, shuttle, %{}, yard.id, "greeting")

    assert {:error, :station_attendant_out_of_range} =
             StationAttendants.talk(@arrival, %{yard | room_id: "main_hangar"}, %{}, yard.id, "greeting")

    contact = greeting(shuttle.id)
    assert Enum.any?(Gateway.dialogue(pilot, contact).topics, &(&1.id == "return_orbit"))
    assert {:error, :quest_offer_required} = Gateway.action(pilot, contact, "gateway.report", nil)

    assert {:error, :quest_offer_required} =
             Gateway.action(pilot, greeting(yard.id), "gateway.report", {shuttle.id, "gateway.report"})

    assert %{step: 1} = Gateway.snapshot(pilot)
    Application.put_env(:spacenova, :groundside_gathering_enabled, false)
    assert Gateway.snapshot(pilot) == nil
    assert Gateway.dialogue(pilot, contact) == contact

    assert {:error, :quest_offer_expired} =
             Gateway.action(pilot, contact, "gateway.report", {shuttle.id, "gateway.report"})
  end

  test "yard training resumes per pilot and signs off exactly once after a fresh powered cut" do
    pilot = player_account_fixture().id
    other = player_account_fixture().id
    assert %{gateway: %{step: 2}} = select_job(pilot, "return_shuttle", "gateway.report")
    assert %{step: 2} = Gateway.snapshot(pilot)
    assert %{step: 1} = Gateway.snapshot(other)
    assert %{gateway: %{step: 3}} = select_job(pilot, "yard_supervisor", "gateway.check_in")
    assert %{gateway: %{step: 4}} = select_job(pilot, "yard_supervisor", "gateway.tools")
    assert %{gateway: %{step: 4}} = select_job(pilot, "anika_rao", "gateway.inspect")

    near = facts(pilot, 90.0, 19.0)
    {:ok, bag} = Inventory.provision(pilot, "personal", "personal", 100_000, 100_000)
    {:ok, {:granted, cutter}} = Inventory.grant(pilot, bag.id, "basic_cutter", 1, "test-cutter")
    {:ok, {:granted, pack}} = Inventory.grant(pilot, bag.id, "basic_power_pack", 1, "test-pack")
    {:ok, _} = SurfaceGathering.change_slot(near, cutter, "equip", "secondary")
    assert %{gateway: %{step: 4}} = select_job(pilot, "anika_rao", "gateway.inspect")
    {:ok, _} = Inventory.equip(pilot, bag.id, pack)
    assert %{gateway: %{step: 5}} = select_job(pilot, "anika_rao", "gateway.inspect")

    old = "groundside-gather-v2:hab-v1-iron_ore-5_5:0"
    {:ok, {:granted, _}} = Inventory.grant(pilot, bag.id, "iron_ore", 2, old)
    assert %{gateway: %{step: 6}} = select_job(pilot, "anika_rao", "gateway.cut")
    assert {:ok, _} = SurfaceGathering.gather(facts(pilot, 105.0, 54.0), "hab-v1-loose_granite-2_1", 0)

    tick = fn progress, ms ->
      SurfaceGathering.cut_tick(near, "hab-v1-granite-1_0", 0, progress, ms, "secondary")
    end

    {:ok, {%{complete: false}, first}} = tick.(nil, 0)
    assert %{gateway: %{step: 6}} = select_job(pilot, "elias_mercer", "gateway.certify")
    {:ok, {_, second}} = tick.(first, 1000)
    {:ok, {_, third}} = tick.(second, 2000)
    {:ok, {%{complete: true}, nil}} = tick.(third, 3000)
    assert Gateway.snapshot(pilot).hint =~ "Elias"
    assert %{gateway: %{complete: true}} = select_job(pilot, "elias_mercer", "gateway.certify")
    assert %{step: 7, complete: true} = Gateway.snapshot(pilot)

    assert {:error, :quest_offer_expired} =
             Gateway.action(pilot, greeting("elias_mercer"), "gateway.certify",
               {"elias_mercer", "gateway.certify"})

    assert %{step: 1} = Gateway.snapshot(other)
    assert {:ok, %{entries: entries}} = Inventory.personal_snapshot(pilot)
    assert Enum.find(entries, &(&1.id == pack)).charge_j == 54_000
    assert Enum.any?(Gateway.dialogue(pilot, greeting("return_shuttle")).topics, &(&1.id == "return_orbit"))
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

  test "cutter requires equipment, aim, sustained time and atomic energy settlement" do
    pilot = player_account_fixture()
    near = facts(pilot.id, 90.0, 19.0)
    node = "hab-v1-granite-1_0"
    assert {:error, :cutter_required} = SurfaceGathering.gather(facts(pilot.id,90.0,17.0),node,0)
    assert {:error, :cutter_required} = SurfaceGathering.cut_tick(near,node,0,nil,0)
    {:ok, bag} = Inventory.provision(pilot.id,"personal","personal",100_000,100_000)
    assert {:ok,{:granted,cutter}} = Inventory.grant(pilot.id,bag.id,"basic_cutter",1,"test-cutter")
    assert {:error, :cutter_required} = SurfaceGathering.cut_tick(near,node,0,nil,0)
    assert {:ok,_} = SurfaceGathering.change_slot(near,cutter,"equip","primary")
    assert {:error, :power_pack_required} = SurfaceGathering.cut_tick(near,node,0,nil,0)
    assert {:ok,{:granted,pack}} = Inventory.grant(pilot.id,bag.id,"basic_power_pack",1,"test-pack")
    assert {:error, :power_pack_required} = SurfaceGathering.cut_tick(near,node,0,nil,0)
    assert {:ok,_} = Inventory.equip(pilot.id,bag.id,pack)
    assert {:error,_} = SurfaceGathering.cut_tick(%{near | pilot: %{near.pilot | yaw: 3.14}},node,0,nil,0)
    assert {:error,_} = SurfaceGathering.cut_tick(%{near | pilot: %{near.pilot | pitch: 0.7}},node,0,nil,0)
    assert {:error,_} = SurfaceGathering.cut_tick(facts(pilot.id,90.0,25.0),node,0,nil,0)
    assert {:error,:cutter_required} = SurfaceGathering.cut_tick(near,node,0,nil,0,"secondary")
    assert {:ok,{%{complete: false,progress: initial},progress}} = SurfaceGathering.cut_tick(near,node,0,nil,0)
    assert initial == 0.0
    assert {:ok,%{entry_id: ^cutter}} = SurfaceGathering.change_slot(near,cutter,"equip","secondary")
    assert {:ok,%{entries: stored}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(stored,&(&1.id==cutter)).slot == "secondary"
    assert {:error,:cutter_required} = SurfaceGathering.cut_tick(near,node,0,progress,500)
    assert {:ok,{%{complete: false,progress: switched},switch}} = SurfaceGathering.cut_tick(near,node,0,progress,500,"secondary")
    assert switched == 0.0
    assert {:ok,{%{complete: false,progress: restarted},reset}} = SurfaceGathering.cut_tick(near,node,0,switch,3000,"secondary")
    assert restarted == 0.0
    assert {:ok,{%{complete: false},p1}} = SurfaceGathering.cut_tick(near,node,0,reset,4000,"secondary")
    assert {:ok,{%{complete: false},p2}} = SurfaceGathering.cut_tick(near,node,0,p1,5000,"secondary")
    assert {:ok,{%{complete: true,already_collected: false,quantity: 12},nil}} =
      SurfaceGathering.cut_tick(near,node,0,p2,6000,"secondary")
    assert {:ok,%{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(entries,&(&1.id==pack)).charge_j == 54_000
    assert Enum.find(entries,&(&1.item_id=="granite")).quantity == 12
    assert {:error,_} = SurfaceGathering.cut_tick(near,node,0,nil,7000,"secondary")
    assert {:ok,{:already_granted,_}} = Inventory.mine_renewable(pilot.id,
      %{id: node,item_id: "granite",quantity: 12},0,pack,DateTime.utc_now(),300,"secondary",cutter)
    assert {:ok,%{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(entries,&(&1.id==pack)).charge_j == 54_000
    assert Enum.find(entries,&(&1.item_id=="granite")).quantity == 12
    assert {:error,:charging_unavailable} = SurfaceGathering.recharge(near)
    assert {:ok,%{charge_j: 60_000}} = SurfaceGathering.recharge(facts(pilot.id,0.0,8.0))
    assert {:ok,%{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(entries,&(&1.id==pack)).charge_j == 60_000
    assert SpaceNova.Skills.practice_counts(pilot.id) == %{mining: 1}
    assert SpaceNova.Skills.competency(pilot.id, :mining) == 0
  end

  test "failed capacity settlement leaves charge and resource receipt untouched" do
    pilot = player_account_fixture()
    {:ok,bag} = Inventory.provision(pilot.id,"personal","personal",2200,2000)
    assert {:ok,{:granted,cutter}} = Inventory.grant(pilot.id,bag.id,"basic_cutter",1,"test-cutter")
    assert {:ok,_} = Inventory.equip(pilot.id,bag.id,cutter,slot: "primary")
    assert {:ok,{:granted,pack}} = Inventory.grant(pilot.id,bag.id,"basic_power_pack",1,"test-pack")
    assert {:ok,_} = Inventory.equip(pilot.id,bag.id,pack)
    node = %{id: "hab-v1-granite-1_0",item_id: "granite",quantity: 12}
    assert {:error,_} = Inventory.mine_renewable(pilot.id,node,0,pack,DateTime.utc_now(),300,"primary",cutter)
    assert {:ok,%{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(entries,&(&1.id==pack)).charge_j == nil
    refute Map.has_key?(Inventory.resource_receipts(pilot.id),node.id)
    assert SpaceNova.Skills.practice_counts(pilot.id) == %{}
  end

  test "loose stones can be collected by hand but deposits require a cutter" do
    pilot = player_account_fixture()
    near = facts(pilot.id,105.0,54.0)
    loose = "hab-v1-loose_granite-2_1"
    assert {:ok,%{nodes: nodes}} = SurfaceGathering.snapshot(near)
    assert %{method: "cut", quantity: 12, respawn_seconds: 300} =
      Enum.find(nodes, &(&1.id == "hab-v1-granite-1_0"))
    assert %{method: "hand",shape: "loose_stone",quantity: 1} = Enum.find(nodes,&(&1.id==loose))
    assert %{method: "cut",shape: "deposit",target_radius: 0.60,collision_radius: 0.95} =
      SurfaceGathering.resource_profile("hab-v1-granite-1_0","granite","Granite")
    assert {:error,_} = SurfaceGathering.cut_tick(near,loose,0,nil,0)
    assert {:ok,%{quantity: 1}} = SurfaceGathering.gather(near,loose,0)
    assert {:error,:cutter_required} = SurfaceGathering.gather(facts(pilot.id,90.0,17.0),"hab-v1-granite-1_0",0)
    assert {:ok,%{entries: [%{item_id: "granite",quantity: 1}]}} = Inventory.personal_snapshot(pilot.id)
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

  test "portable bench trials consume once, validate in order and unlock only the studied masonry designs" do
    alias SpaceNova.Research
    alias SpaceNova.World.SurfaceEquipment

    pilot = player_account_fixture()
    other = player_account_fixture()
    near = facts(pilot.id, 4.0, 10.5) |> Map.put(:occupied_bounds, [])
    foundation = "engineering.foundation"
    masonry = "construction.basic_masonry"
    assert {:error, :basic_research_bench_required} = Inventory.starter_research(near, foundation, "start")
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)
    for {item, quantity} <- [{"scrap_metal", 7}, {"branch", 3}, {"copper_wire", 2},
      {"salvaged_energy_cell", 1}, {"basic_polymer", 1}, {"granite", 1}, {"basic_power_pack", 1}] do
      assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, item, quantity, "starter-" <> item)
    end
    assert {:ok, {:crafted, _}} = Inventory.craft_personal(pilot.id, "basic_research_bench", "bench")
    assert {:ok, {:crafted, projector}} = Inventory.craft_personal(pilot.id, "construction_projector", "projector")
    assert {:ok, _} = Inventory.equip(pilot.id, bag.id, projector, slot: "secondary")
    assert {:ok, %{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    pack = Enum.find(entries, &(&1.item_id == "basic_power_pack"))
    assert {:ok, _} = Inventory.equip(pilot.id, bag.id, pack.id)
    assert {:ok, %{territorial_claim: %{owned: false, entry_id: nil}, construction_blueprints: [], power: %{slots: %{"secondary" => %{item_id: "construction_projector", projector_ready: true, ready: false}}}}} =
      SurfaceGathering.snapshot(near)
    assert {:error, _} = SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", near)
    assert {:error, :return_to_earth_settlement} =
      Inventory.starter_research(facts(pilot.id, 85.0, 20.0), foundation, "start")
    assert {:error, :unexpected_research_stage} = Inventory.starter_research(near, foundation, "validation")
    assert {:error, _} = Inventory.starter_research(near, masonry, "start")
    refute MapSet.member?(Research.knowledge(pilot.id).evidence, "earth.granite_sample")
    assert {:ok, %{entries: after_rejection}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(after_rejection, &(&1.item_id == "granite")).quantity == 1
    assert {:ok, %{stage: "analysis"}} = Inventory.starter_research(near, foundation, "start")
    assert {:ok, %{stage: "analysis", already_recorded: true}} =
      Inventory.starter_research(near, foundation, "start")
    assert {:ok, %{stage: "prototype"}} = Inventory.starter_research(near, foundation, "analysis")
    assert {:ok, %{stage: "prototype", already_recorded: true}} =
      Inventory.starter_research(near, foundation, "analysis")
    assert {:ok, %{stage: "validation"}} = Inventory.starter_research(near, foundation, "prototype")
    assert {:ok, %{stage: "acquired"}} = Inventory.starter_research(near, foundation, "validation")
    assert Research.researched?(pilot.id, foundation)
    assert SurfaceEquipment.construction_blueprints(pilot.id) == []

    for {stage, next} <- [{"start", "analysis"}, {"analysis", "prototype"},
      {"prototype", "validation"}, {"validation", "acquired"}] do
      assert {:ok, %{stage: ^next}} = Inventory.starter_research(near, masonry, stage)
      assert {:ok, %{stage: ^next, already_recorded: true}} =
        Inventory.starter_research(near, masonry, stage)
      if stage == "analysis" do
        assert {:error, :insufficient_materials} = Inventory.starter_research(near, masonry, "prototype")
        refute Research.researched?(pilot.id, masonry)
        assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, "granite", 7, "extra-granite")
      end
    end
    assert Research.researched?(pilot.id, masonry)
    refute Research.researched?(other.id, masonry)
    assert SurfaceEquipment.construction_blueprints(other.id) == []
    assert length(SurfaceEquipment.construction_blueprints(pilot.id)) == 23
    assert {:ok, %{construction_blueprints: designs}} = SurfaceGathering.snapshot(near)
    assert designs == Core.World.ConstructionBlueprints.all()
    assert SpaceNova.Skills.practice_counts(pilot.id) == %{mechanical_engineering: 1, construction: 1}
    assert {:ok, %{entries: entries}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(entries, &(&1.item_id == "granite")).quantity == 5
    refute Enum.any?(entries, &(&1.item_id in ["scrap_metal", "branch"]))
    assert {:error, _} = SurfaceEquipment.construction_project(pilot.id, "granite_wall", "primary", near)
    assert {:ok, %{can_confirm: false, granite_held: 5, blueprint: %{id: "granite_wall"}}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", near)
    assert {:error, :territorial_claim_required} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", near, %{x: 4.0, z: 8.0, yaw: 0.0})
    assert {:error, :territorial_claim_required} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", near, %{x: 50.0, z: 8.0, yaw: 0.0})
    assert {:ok, %{entries: ^entries}} = Inventory.personal_snapshot(pilot.id)
    assert {:ok, {:granted, claim_kit}} = Inventory.grant(pilot.id, bag.id, "territorial_claim", 1, "claim-kit")
    wild = facts(pilot.id, 90.0, 20.0) |> Map.put(:occupied_bounds, [])
    assert {:ok, %{territorial_claim: %{owned: false, entry_id: ^claim_kit}}} = SurfaceGathering.snapshot(wild)
    assert {:ok, %{id: claim_id, kind: "territorial_claim", owned: true}} =
      Inventory.claim_territory(pilot.id, claim_kit, "masonry-plot", %{x: 90.0, z: 17.5, yaw: 0.0}, wild)
    assert {:ok, %{territorial_claim: %{owned: true, entry_id: nil}}} = SurfaceGathering.snapshot(wild)
    assert {:ok, %{can_confirm: false, pose: %{x: 92.5}}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", wild,
        %{x: 92.5, z: 20.0, yaw: 0.0})
    # First isolate player collision, then move clear so the same proposal
    # reaches the territory-boundary validation rather than failing earlier.
    overlapping = %{wild | pilot: %{wild.pilot | x: 100.0}}
    assert {:error, :placement_blocked} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", overlapping,
        %{x: 101.0, z: 20.0, yaw: 0.0})
    edge = %{wild | pilot: %{wild.pilot | x: 99.0}}
    assert {:error, :outside_owned_territory} =
      SurfaceEquipment.construction_project(pilot.id, "granite_wall", "secondary", edge,
        %{x: 101.0, z: 20.0, yaw: 0.0})

    snap = %{x: 90.0, z: 17.5, yaw: 0.0}
    assert {:ok, %{claim_anchor: %{id: ^claim_id}, can_confirm: false}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_foundation", "secondary", wild)
    assert {:ok, %{status: "claim_foundation", can_confirm: false, granite_held: 5}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_foundation", "secondary", wild, snap)
    assert {:error, :insufficient_materials} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "not-enough", snap, wild)
    assert {:ok, %{entries: short}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(short, &(&1.item_id == "granite")).quantity == 5
    assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, "granite", 1, "last-granite")
    assert {:ok, %{status: "claim_foundation", can_confirm: true, pose: %{foundation: %{top_y: top}}}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_foundation", "secondary", wild, snap)
    assert {:error, _} = Inventory.build_claim_foundation(other.id, claim_id, "secondary", "foreign", snap,
      %{wild | user_id: other.id})
    assert {:error, :foundation_grid_required} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "off-centre", %{snap | x: 90.1}, wild)
    assert {:error, _} = Inventory.build_claim_foundation(pilot.id, claim_id, "primary", "wrong-tool", snap, wild)
    assert {:error, _} = Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "occupied", snap,
      %{wild | occupied_bounds: [%{min_x: 89.1, max_x: 89.2, min_z: 17.0, max_z: 18.0}]})
    assert {:ok, %{entries: before_build}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(before_build, &(&1.item_id == "granite")).quantity == 6
    assert {:ok, %{id: ^claim_id, foundation: %{top_y: ^top}, owned: true}} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "first-foundation", snap, wild)
    assert {:ok, %{entries: after_build}} = Inventory.personal_snapshot(pilot.id)
    refute Enum.any?(after_build, &(&1.item_id == "granite"))
    assert {:ok, %{id: ^claim_id}} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "first-foundation", snap, wild)
    assert {:error, :foundation_already_built} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "duplicate", snap, wild)
    assert {:ok, %{entries: ^after_build}} = Inventory.personal_snapshot(pilot.id)
    assert {:ok, floor_y} = CompiledSurface.ground(90.0, 18.4)
    assert_in_delta top, floor_y + 0.15, 1.0e-6
    assert {:ok, ^top} = CompiledSurface.walking_ground(90.0, 18.4)
    assert CompiledSurface.clear_step?(90.0, 18.6, 90.0, 18.45)
    refute CompiledSurface.clear_step?(90.0, 18.25, 90.0, 18.1)
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert {:ok, ^top} = CompiledSurface.walking_ground(90.0, 18.4)
    assert {:ok, %{instances: [%{id: ^claim_id, owned: true, foundation: %{top_y: ^top}}]}} =
      SpaceNova.World.TerritorialClaim.snapshot(wild)

    assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, "granite", 12, "grid-granite")
    adjacent = %{x: 92.0, z: 17.5, yaw: 0.0}
    from = %{wild | pilot: %{wild.pilot | x: 92.0}}
    assert {:error, :foundation_needs_neighbor} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "disconnected",
        %{adjacent | x: 94.0}, from)
    assert {:error, :request_key_conflict} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "first-foundation", adjacent, from)
    assert {:ok, %{status: "claim_foundation", can_confirm: true, pose: %{foundation: %{top_y: ^top}}}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_foundation", "secondary", from, adjacent)
    assert {:ok, %{foundation_tiles: [%{i: 1, j: 0, top_y: ^top}]}} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "second-tile", adjacent, from)
    assert {:ok, %{foundation_tiles: [%{i: 1, j: 0}]}} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "second-tile", adjacent, from)
    assert {:ok, %{entries: expanded}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(expanded, &(&1.item_id == "granite")).quantity == 6
    assert {:ok, ^top} = CompiledSurface.walking_ground(92.0, 17.5)
    assert CompiledSurface.clear_step?(90.9, 18.3, 91.05, 18.3)
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert {:ok, %{instances: [%{id: ^claim_id, foundation_tiles: [%{i: 1, j: 0, top_y: ^top}]}]}} =
      SpaceNova.World.TerritorialClaim.snapshot(from)

    # A permanent door frame must leave a walkable opening and protect its support.
    assert {:ok, %{status: "claim_piece", can_confirm: true, granite_cost: 5}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_doorway", "secondary", from, adjacent)
    for _ <- 1..2 do
      assert {:ok, %{pieces: [%{socket: "edge0"}]}} =
        Inventory.build_claim_piece(pilot.id, claim_id, "secondary", "frame", "granite_doorway", adjacent, from)
    end
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert CompiledSurface.valid?(92.0, 16.6)
    refute CompiledSurface.valid?(91.2, 16.6)

    operate = fn open, state ->
      Inventory.set_claim_door(pilot.id, claim_id, {1, 0}, "edge0", open, state)
    end
    inside = %{from | pilot: %{from.pilot | z: 17.5}}
    assert {:error, :door_out_of_reach} = operate.(false, from)
    assert {:error, :doorway_occupied} = operate.(false, %{from | pilot: %{from.pilot | z: 16.6}})
    assert {:error, :doorway_occupied} = operate.(false, %{inside | occupied_bounds: [
      %{min_x: 91.8, max_x: 92.2, min_z: 16.4, max_z: 16.8}
    ]})
    assert {:error, :invalid_door} =
      Inventory.set_claim_door(pilot.id, claim_id, {1, 0}, "edge1", false, inside)
    assert {:error, :invalid_door} =
      Inventory.set_claim_door(pilot.id, Ecto.UUID.generate(), {1, 0}, "edge0", false, inside)
    assert {:ok, %{open: false}} = operate.(false, inside)
    assert {:ok, %{open: false}} = operate.(false, inside)
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    refute CompiledSurface.valid?(92.0, 16.6)
    assert {:ok, %{instances: [%{pieces: [%{open: false}]}]}} =
      SpaceNova.World.TerritorialClaim.snapshot(inside)
    assert {:ok, %{open: true}} = operate.(true, inside)
    assert CompiledSurface.valid?(92.0, 16.6)
    refute CompiledSurface.valid?(91.2, 16.6)

    assert {:error, :piece_support_required} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {1, 0}, from)
    # Exercise the real SQL receipt, door, height check and refund path on stacked cells.
    assert {:ok, {:granted, _}} = Inventory.grant(pilot.id, bag.id, "granite", 23, "tower-materials")
    above = Map.put(adjacent, :level, 1)
    upper = %{inside | pilot: Map.put(inside.pilot, :y, top + 2.56)} |> Map.put(:level, 1)
    build = fn id, key, target, state ->
      Inventory.build_claim_piece(pilot.id, claim_id, "secondary", key, id, target, state)
    end
    assert {:ok, _} = build.("granite_deck", "ceiling", adjacent, from)
    assert {:error, :wrong_storey} = build.("granite_doorway", "upstairs", above, from)
    assert {:error, :request_key_conflict} = build.("granite_doorway", "frame", above, upper)
    assert {:ok, _} = build.("granite_doorway", "upstairs", above, upper)
    assert {:ok, %{open: false}} = operate.(false, upper)
    assert {:ok, %{granite_cost: 10, can_confirm: true}} =
      SurfaceEquipment.construction_project(pilot.id, "granite_deck", "secondary", upper, above)
    for _ <- 1..2, do: assert {:ok, _} = build.("granite_deck", "upper-ceiling", above, upper)
    assert {:ok, %{entries: spent}} = Inventory.personal_snapshot(pilot.id)
    assert Enum.find(spent, &(&1.item_id == "granite")).quantity == 1
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert CompiledSurface.valid?(92.0, 16.6)
    refute CompiledSurface.valid?(CompiledSurface.current(), 92.0, 16.6, top + 2.56)
    assert {:error, :piece_support_required} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "roof", {1, 0}, from)
    for {kind, amount, state} <- [{"roof", 7, upper}, {"edge0", 3, upper}, {"roof", 6, from}] do
      assert {:ok, %{token: removal, quantity: ^amount}} =
        SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", kind, {1, 0}, state)
      assert {:ok, %{quantity: ^amount}} =
        Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", kind, {1, 0}, removal, state)
    end

    assert {:ok, %{token: frame_token, quantity: 3}} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "edge0", {1, 0}, from)
    assert {:ok, %{quantity: 3}} =
      Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", "edge0", {1, 0}, frame_token, from)
    assert {:error, :foundation_request_retired} =
      Inventory.build_claim_piece(pilot.id, claim_id, "secondary", "frame", "granite_doorway", adjacent, from)
    assert CompiledSurface.valid?(91.2, 16.6)

    # Extend once more, then verify that an intermediate slab and the centre
    # cannot be removed while they support another connected cell.
    far = %{from | pilot: %{from.pilot | x: 94.0}}
    assert {:ok, %{foundation_tiles: [_, _]}} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "third-tile", %{adjacent | x: 94.0}, far)
    assert {:error, :foundation_supports_other_tiles} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {1, 0}, from)
    assert {:error, :foundation_supports_other_tiles} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {0, 0}, wild)
    assert {:error, :remove_foundations_first} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "claim", {0, 0}, wild)
    assert {:error, _} =
      SurfaceEquipment.demolition_preview(other.id, claim_id, "secondary", "foundation", {2, 0}, %{far | user_id: other.id})
    assert {:error, _} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "primary", "foundation", {2, 0}, far)
    assert {:error, :demolition_out_of_reach} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {2, 0}, wild)
    assert {:error, :demolition_occupied} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {2, 0},
        %{far | pilot: %{far.pilot | z: 17.5}})
    assert {:ok, %{token: token, quantity: 4}} =
      SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", "foundation", {2, 0}, far)
    assert {:error, :demolition_target_changed} =
      Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", "foundation", {2, 0}, String.duplicate("0", 64), far)
    assert {:ok, %{quantity: 4, item_id: "granite"}} =
      Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", "foundation", {2, 0}, token, far)
    assert {:error, :foundation_not_built} =
      Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", "foundation", {2, 0}, token, far)
    assert {:ok, %{entries: refunded}} = Inventory.personal_snapshot(pilot.id)
    # Teardown is lossy: 1 held, then +7 +3 +6 +3 recovered, -6 to rebuild the
    # third tile and +4 for removing it again.
    assert Enum.find(refunded, &(&1.item_id == "granite")).quantity == 18
    assert {:ok, raw} = CompiledSurface.ground(94.0, 17.5)
    assert {:ok, ^raw} = CompiledSurface.walking_ground(94.0, 17.5)

    # A delayed build replay cannot recreate the removed tile.
    assert {:error, :foundation_request_retired} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "third-tile", %{adjacent | x: 94.0}, far)
    # Rebuilding the cell cannot reuse an earlier demolition confirmation.
    assert {:ok, _} =
      Inventory.build_claim_foundation(pilot.id, claim_id, "secondary", "rebuilt-third-tile", %{adjacent | x: 94.0}, far)
    assert {:error, :demolition_target_changed} =
      Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", "foundation", {2, 0}, token, far)
    for {kind, cell, location} <- [{"foundation", {2, 0}, far}, {"foundation", {1, 0}, from},
      {"foundation", {0, 0}, wild}, {"claim", {0, 0}, wild}] do
      assert {:ok, %{token: current_token}} =
        SurfaceEquipment.demolition_preview(pilot.id, claim_id, "secondary", kind, cell, location)
      assert {:ok, _} = Inventory.demolish_claim_piece(pilot.id, claim_id, "secondary", kind, cell, current_token, location)
    end
    assert {:ok, %{entries: cleared}} = Inventory.personal_snapshot(pilot.id)
    # 12 left after rebuilding the third tile, then three lossy foundation refunds.
    assert Enum.find(cleared, &(&1.item_id == "granite")).quantity == 12 + 3 * 4
    assert Enum.find(cleared, &(&1.item_id == "territorial_claim")).quantity == 1
    assert :ok = SpaceNova.World.EquipmentRestoration.restore()
    assert {:ok, %{instances: []}} = SpaceNova.World.TerritorialClaim.snapshot(wild)
    assert {:ok, ^floor_y} = CompiledSurface.walking_ground(90.0, 18.4)
  end

  test "seven stacked flights support an eight-storey circuit and a saved top-floor pose" do
    alias Core.World.{ClaimFoundation, ClaimPiece, ConstructionBlueprints, StationInterior, Territory}
    cells = for i <- 1..2, j <- -1..1, do: {i, j}
    tiles = Map.new(cells, &{ClaimFoundation.key(&1), "tile-" <> ClaimFoundation.key(&1)})
    claim = %{x: 90.0, z: 0.0, foundation_top_y: 0.2, foundation_request_key: "centre",
      foundation_tiles: tiles, pieces: %{}}

    build = fn c, shape, i, j, q, level ->
      {:ok, b} = ConstructionBlueprints.fetch("granite_" <> shape)
      proposal = %{x: c.x + 2*i, z: c.z + 2*j, yaw: q * :math.pi()/2, level: level}
      assert {:ok, piece, record} = ClaimPiece.project(c, b, proposal, %{})
      key = ClaimPiece.key({i,j}, piece.socket, level)
      %{c | pieces: Map.put(c.pieces, key, Map.put(record, "key", key))}
    end

    tower = Enum.reduce(0..6, claim, fn level, c ->
      c = Enum.reduce(cells -- [{1,0}], c, fn {i,j}, acc ->
        acc |> build.("wall", i, j, if(i == 1, do: 1, else: -1), level)
            |> build.("deck", i, j, 0, level)
      end)
      build.(c, "flight", 1, 0, 0, level)
    end)
    tower = tower |> build.("doorway", 1, -1, 0, 7) |> build.("sloped_roof", 1, -1, 0, 7)
    assert {:ok, pieces} = ClaimPiece.restore(tower)
    assert_in_delta Enum.max(Enum.map(pieces, &(&1.y + &1.height))) - 0.2, 21.32, 1.0e-6
    for key <- ["1:-1:roof", "1:0:flight:4", "1:-1:edge1"] do
      assert {:error, _} = ClaimPiece.restore(%{tower | pieces: Map.delete(tower.pieces, key)})
    end
    for {shape, level} <- [{"wall", 8}, {"wall", -1}, {"deck", 7}, {"flight", 7}, {"wall", 1.0}] do
      {:ok, blueprint} = ConstructionBlueprints.fetch("granite_" <> shape)
      assert {:error, _} = ClaimPiece.project(tower, blueprint, %{x: 94, z: 0, yaw: 0, level: level}, %{})
    end

    {:ok, extensions} = ClaimFoundation.extensions(tower)
    row = %{id: "tower", kind: "territorial_claim", x: 90.0, y: 0.05, z: 0.0,
      territory: Territory.bounds(90.0, 0.0), bounds: %{min_x: 89.6, max_x: 90.4, min_z: -0.4, max_z: 0.4},
      foundation: ClaimFoundation.descriptor(90.0, 0.0, 0.2), foundation_tiles: extensions, pieces: pieces}
    assert :ok = CompiledSurface.restore_equipment(CompiledSurface.id(), [row])

    # Climb, cross the landing and loop back along the open side.
    circuit = (for k <- 1..32, do: [92.0, 2-k/8]) ++
              (for k <- 1..16, do: [92+k/8, -2.0]) ++
              (for k <- 1..32, do: [94.0, -2+k/8]) ++
              (for k <- 1..16, do: [94-k/8, 2.0])
    walk = fn start, path ->
      Enum.reduce(Enum.chunk_every(path, 8), start, fn segment, pose ->
        seq = Map.get(pose, :compiled_seq, 0) + 1
        packet = %{"zone" => CompiledSurface.id(), "seq" => seq, "path" => segment,
          "yaw" => 0.0, "pitch" => 0.0, "walk_y" => 999}
        assert {:ok, next} = CompiledSurface.accept_path(pose, packet, seq*1000)
        next
      end)
    end
    start = %{x: 92.0, z: 2.0, yaw: 0.0, room_id: "earth_surface"}
    top = walk.(start, List.duplicate(circuit, 7) |> Enum.concat())
    assert_in_delta top.walk_y, 18.12, 1.0e-6
    region = Core.World.EarthArrival.region_id()
    saved = StationInterior.dump(top, region)
    assert {:ok, restored} = StationInterior.from_saved(saved, region)
    assert_in_delta Core.World.EarthArrival.elevation(restored), top.walk_y, 1.0e-6
    reverse = Enum.reverse([[92.0, 2.0] | Enum.drop(circuit, -1)])
    ground = walk.(restored, List.duplicate(reverse, 7) |> Enum.concat())
    assert_in_delta ground.walk_y, 0.2, 1.0e-6
  end

  test "a grandfathered console near the setback keeps its original building limits" do
    alias SpaceNova.World.TerritorialClaim
    alias Core.World.ClaimFoundation
    revision = "eqg:" <> @sha
    claim = %TerritorialClaim{grid_radius: 2, surface_revision: revision, x: 82.0, z: 0.0,
      y: 0.05, yaw: 0.0, foundation_top_y: 0.2, foundation_request_key: "base"}
    assert {:ok, %{grid_radius: 2, territory: %{min_x: 77.0, max_x: 87.0}}} =
      TerritorialClaim.descriptor(claim, revision)
    assert {:error, _} = TerritorialClaim.descriptor(%{claim | grid_radius: 5}, revision)
    assert {:error, :foundation_grid_required} =
      ClaimFoundation.cell(%{x: 88.0, z: 0.0, yaw: 0.0}, claim)
  end

  test "claim confirmation is durable, consumes once and protects the whole plot" do
    alias SpaceNova.World.{SurfaceEquipment, TerritorialClaim, EquipmentRestoration}
    pilot = player_account_fixture()
    rival = player_account_fixture()
    {:ok, bag} = Inventory.provision(pilot.id, "personal", "personal", 100_000, 100_000)
    {:ok, other_bag} = Inventory.provision(rival.id, "personal", "personal", 100_000, 100_000)
    {:ok, {:granted, kit}} = Inventory.grant(pilot.id, bag.id, "territorial_claim", 1, "claim-kit")
    {:ok, {:granted, other_kit}} = Inventory.grant(rival.id, other_bag.id, "territorial_claim", 1, "claim-kit")
    near = facts(pilot.id, 77.0, 0.0) |> Map.put(:occupied_bounds, [])
    blocked = %{x: 79.0, z: 0.0, yaw: 0.0}
    assert {:error, :territory_unavailable} = Inventory.claim_territory(pilot.id, kit, "blocked", blocked, near)
    assert {:ok, %{entries: [%{id: ^kit}]}} = Inventory.personal_snapshot(pilot.id)
    wild = facts(pilot.id, 90.0, 20.0) |> Map.put(:occupied_bounds, [])
    pose = %{x: 90.0, z: 17.5, yaw: 0.0}
    assert {:ok, %{can_confirm: true, territory: %{min_x: 79.0, max_x: 101.0}}} =
      SurfaceEquipment.preview(pilot.id, kit, pose, wild)
    assert {:ok, %{id: id, owned: true}} = Inventory.claim_territory(pilot.id, kit, "first", pose, wild)
    assert {:ok, %{entries: []}} = Inventory.personal_snapshot(pilot.id)
    assert {:ok, %{id: ^id}} = Inventory.claim_territory(pilot.id, kit, "first", pose, wild)
    assert {:error, :request_key_conflict} =
      Inventory.claim_territory(pilot.id, kit, "first", %{pose | x: 91.0}, wild)
    refute CompiledSurface.valid?(90.0, 17.5)
    assert CompiledSurface.valid?(92.0, 18.0)
    assert {:ok, %{instances: [%{id: ^id, owned: true}]}} = TerritorialClaim.snapshot(wild)
    competitor = facts(rival.id, 110.0, 20.0) |> Map.put(:occupied_bounds, [])
    assert {:ok, %{instances: [%{id: ^id, owned: false}]}} = TerritorialClaim.snapshot(competitor)
    assert {:error, :territory_unavailable} =
      Inventory.claim_territory(rival.id, other_kit, "overlap", %{x: 110.0, z: 17.5, yaw: 0.0}, competitor)
    assert {:ok, %{entries: [%{id: ^other_kit}]}} = Inventory.personal_snapshot(rival.id)
    assert :ok = EquipmentRestoration.restore()
    refute CompiledSurface.valid?(90.0, 17.5)
  end
end
