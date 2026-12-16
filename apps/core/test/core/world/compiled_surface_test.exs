defmodule Core.World.CompiledSurfaceTest do
  use ExUnit.Case, async: false
  alias Core.World.{CompiledCollision, CompiledSurface}

  defp triangle(points) do
    for {x, y, z} <- points, into: <<>> do
      <<x::little-float-32, y::little-float-32, z::little-float-32>>
    end
  end

  defp candidate do
    digest = :crypto.hash(:sha256, "compiled surface fixture")
    floor_a = triangle([{-20.0, 0.05, -20.0}, {20.0, 0.05, -20.0}, {-20.0, 0.05, 20.0}])
    floor_b = triangle([{20.0, 0.05, 20.0}, {-20.0, 0.05, 20.0}, {20.0, 0.05, -20.0}])
    wall = triangle([{2.0, 0.05, 2.0}, {2.0, 3.0, 12.0}, {2.0, 0.05, 12.0}])
    cell = floor_a <> floor_b <> wall
    data = <<"SNC1", 64::little-32, -1::little-signed-32, -1::little-signed-32,
             2::little-32, 2::little-32, 12::little-32, digest::binary,
             0::little-32, 3::little-32, 6::little-32, 9::little-32, 12::little-32,
             cell::binary, cell::binary, cell::binary, cell::binary>>
    {:ok, index} = CompiledCollision.decode(data, digest)
    %{manifest: %{"region_id" => "sol:surface:earth:arrival_site",
                  "archive" => %{"sha256" => Base.encode16(digest, case: :lower)}},
      collision: index}
  end

  setup do
    CompiledSurface.clear()
    on_exit(fn -> CompiledSurface.clear() end)
    :ok
  end

  test "commission requires both arrival and return support and uses archive identity" do
    zone = candidate()
    assert :ok = CompiledSurface.commission(zone)
    assert CompiledSurface.active?()
    assert CompiledSurface.id() == "eqg:" <> zone.manifest["archive"]["sha256"]
    assert {:ok, y} = CompiledSurface.ground(0.0, 8.0)
    assert_in_delta y, 0.05, 0.00001
    assert CompiledSurface.valid?(0.0, 0.0)
    assert {:error, :unsupported_ground} = CompiledSurface.ground(61.0, 0.0)
  end

  test "rejects unsupported ground and conservative swept wall crossing" do
    assert :ok = CompiledSurface.commission(candidate())
    assert CompiledSurface.clear_step?(0.0, 8.0, 0.3, 8.0)
    refute CompiledSurface.clear_step?(1.5, 8.0, 2.2, 8.0)
    refute CompiledSurface.valid?(2.0, 8.0)
    refute CompiledSurface.clear_step?(19.9, 8.0, 20.1, 8.0)
  end
  test "client paths spend server-clock credit and reject stale or blocked steps" do
    assert :ok = CompiledSurface.commission(candidate())
    pose = %{room_id: "earth_surface", x: 0.0, z: 8.0, yaw: 0.0}
    input = %{"zone" => CompiledSurface.id(), "seq" => 1, "path" => [[0.15, 8.0]],
              "yaw" => 0.0, "pitch" => 0.0}
    assert {:ok, next} = CompiledSurface.accept_path(pose, input, 1000)
    assert next.x == 0.15
    assert {:error, _} = CompiledSurface.accept_path(next, input, 1100)
    assert {:error, _} =
      CompiledSurface.accept_path(next, %{input | "seq" => 2, "path" => [[10.0, 8.0]]}, 1100)
    assert {:error, _} =
      CompiledSurface.accept_path(%{pose | x: 1.6}, %{input | "path" => [[1.75, 8.0]]}, 1100)
    assert {:ok, later} =
      CompiledSurface.accept_path(next, %{input | "seq" => 2, "path" => [[0.30, 8.0]]}, 1100)
    assert later.x == 0.30
  end
  test "restored equipment blocks movement, survives invalid replacement, and protects return" do
    assert :ok = CompiledSurface.commission(candidate())
    revision = CompiledSurface.id()
    bounds = %{min_x: -3.5, max_x: -2.5, min_z: 7.5, max_z: 8.5}
    assert :ok = CompiledSurface.restore_equipment(revision, [%{id: "terminal", bounds: bounds}])
    refute CompiledSurface.valid?(-3.0, 8.0)
    refute CompiledSurface.clear_step?(-2.1, 8.0, -2.25, 8.0)
    assert CompiledSurface.clear_step?(-2.1, 8.0, -2.0, 8.0)

    pose = %{room_id: "earth_surface", x: -2.1, z: 8.0, yaw: 0.0}
    packet = %{"zone" => revision, "seq" => 1, "path" => [[-2.25, 8.0]],
               "yaw" => 0.0, "pitch" => 0.0}
    assert {:error, :compiled_collision_blocked} = CompiledSurface.accept_path(pose, packet, 1000)
    assert {:error, _} = CompiledSurface.restore_equipment("wrong", [])
    protected = %{min_x: -0.5, max_x: 0.5, min_z: 3.0, max_z: 4.0}
    assert {:error, _} = CompiledSurface.restore_equipment(revision, [%{id: "blocked", bounds: protected}])
    assert CompiledSurface.equipment_bounds() == %{"terminal" => bounds}
    assert :ok = CompiledSurface.restore_equipment(revision, [])
    assert CompiledSurface.valid?(-3.0, 8.0)
  end

  test "collision supports sloping exterior terrain beyond the old settlement boundary" do
    digest = :crypto.hash(:sha256, "wide fixture")
    a = triangle([{-120.0, -12.0, -120.0}, {120.0, 12.0, -120.0}, {-120.0, -12.0, 120.0}])
    b = triangle([{120.0, 12.0, 120.0}, {-120.0, -12.0, 120.0}, {120.0, 12.0, -120.0}])
    offsets = for i <- 0..16, into: <<>>, do: <<(i * 2)::little-32>>
    data = <<"SNC1", 64::little-32, -2::little-signed-32, -2::little-signed-32,
      4::little-32, 4::little-32, 32::little-32, digest::binary, offsets::binary,
      (:binary.copy(a <> b, 16))::binary>>
    {:ok, index} = CompiledCollision.decode(data, digest)
    assert :ok = CompiledSurface.commission(%{manifest: %{
      "region_id" => "sol:surface:earth:arrival_site",
      "archive" => %{"sha256" => Base.encode16(digest, case: :lower)}}, collision: index})
    assert {:ok, y} = CompiledSurface.ground(80.0, 0.0)
    assert_in_delta y, 8.0, 0.00001
    assert CompiledSurface.clear_step?(80.0, 0.0, 80.15, 0.0)
    refute CompiledSurface.valid?(121.0, 0.0)
  end

  test "regional collision traverses distant cells and high elevations without invented ground" do
    digest = :crypto.hash(:sha256, "regional fixture")
    a = triangle([{-20.0, 0.0, -20.0}, {20.0, 0.0, -20.0}, {-20.0, 0.0, 20.0}])
    b = triangle([{20.0, 0.0, 20.0}, {-20.0, 0.0, 20.0}, {20.0, 0.0, -20.0}])
    c = triangle([{3960.0, 500.0, -20.0}, {4040.0, 508.0, -20.0}, {3960.0, 500.0, 20.0}])
    d = triangle([{4040.0, 508.0, 20.0}, {3960.0, 500.0, 20.0}, {4040.0, 508.0, -20.0}])
    wall = triangle([{4002.0, 500.0, -10.0}, {4002.0, 512.0, 10.0}, {4002.0, 500.0, 10.0}])
    # Build a sparse SNC1 fixture with only the two terrain patches populated.
    cells = for z <- -1..0, x <- -1..63 do
      cond do
        x in -1..0 -> a <> b
        x in 61..63 -> c <> d <> wall
        true -> <<>>
      end
    end
    {offsets, count} = Enum.map_reduce(cells, 0, fn raw, n ->
      {<<n::little-32>>, n + div(byte_size(raw),36)}
    end)
    data = <<"SNC1",64::little-32,-1::little-signed-32,-1::little-signed-32,
      65::little-32,2::little-32,count::little-32,digest::binary,
      (IO.iodata_to_binary(offsets))::binary,count::little-32,(IO.iodata_to_binary(cells))::binary>>
    {:ok,index} = CompiledCollision.decode(data,digest)
    assert :ok = CompiledSurface.commission(%{manifest: %{
      "region_id" => "sol:surface:earth:arrival_site",
      "archive" => %{"sha256" => Base.encode16(digest,case: :lower)}},collision: index})
    assert CompiledSurface.half() == 8000.0
    assert {:ok,y} = CompiledSurface.ground(4000.0,0.0)
    assert_in_delta y,504.0,0.001
    assert CompiledSurface.clear_step?(4000.0,0.0,4000.15,0.0)
    refute CompiledSurface.clear_step?(4001.6,0.0,4001.75,0.0)
    assert {:error,:unsupported_ground} = CompiledSurface.ground(2000.0,0.0)
    assert {:error,:unsupported_ground} = CompiledSurface.ground(8001.0,0.0)
    pose=%{room_id: "earth_surface",x: 4000.0,z: 0.0,yaw: 0.0}
    packet=%{"zone"=>CompiledSurface.id(),"seq"=>1,"path"=>[[4000.15,0.0]],"yaw"=>0.0,"pitch"=>0.0}
    assert {:ok,%{x: 4000.15}} = CompiledSurface.accept_path(pose,packet,1000)
  end

  test "movement credit waits are distinct from a genuine collision rejection" do
    assert :ok = CompiledSurface.commission(candidate())
    pose = %{room_id: "earth_surface", x: 0.0, z: 8.0, yaw: 0.0,
             compiled_credit: 0.0, compiled_at_ms: 1000}
    input = %{"zone" => CompiledSurface.id(), "seq" => 1, "path" => [[0.15, 8.0]],
              "yaw" => 0.0, "pitch" => 0.0}
    assert {:error, :compiled_credit_wait} = CompiledSurface.accept_path(pose, input, 1000)
    assert {:ok, _} = CompiledSurface.accept_path(pose, input, 1100)
    assert {:error, :compiled_collision_blocked} =
      CompiledSurface.accept_path(%{pose | x: 1.6}, %{input | "path" => [[1.75, 8.0]]}, 1100)
  end

  test "server-issued per-pilot deposit snapshots block paths until the exact generation is cut" do
    alias Core.World.{Entity, MapServer}
    assert :ok = CompiledSurface.commission(candidate())
    revision = CompiledSurface.id()
    pose = %{room_id: "earth_surface", x: 0.0, z: 8.0, yaw: 0.0, pitch: 0.0}
    ship = fn id, session ->
      struct(Entity, id: id, player_id: id, session_id: session, status: :alive,
        docked: true, docked_station_id: "sol:base:earth")
    end
    state = %{docked_ships: %{1 => ship.(1, 11), 2 => ship.(2, 22)},
      station_avatars: %{1 => pose, 2 => pose}, station_inputs: %{}, surface_resource_colliders: %{}}
    rock = %{id: "rock", generation: 3, shape: "deposit", method: "cut",
      x: 1.4, z: 8.0, collision_radius: 0.95}
    snapshot = fn _ -> {:ok, %{enabled: true, surface_revision: revision, nodes: [rock]}} end

    assert {:reply, {:ok, _}, state} =
      MapServer.handle_call({:surface_equipment_preview, 11, 1, snapshot, :snapshot}, nil, state)
    assert {:reply, {:ok, _}, state} =
      MapServer.handle_call({:surface_equipment_preview, 22, 2, snapshot, :snapshot}, nil, state)
    packet = %{"mode" => "compiled_pose_v1", "zone" => revision, "seq" => 1,
      "path" => [[0.18, 8.0]], "yaw" => 0.0, "pitch" => 0.0}
    assert {:reply, {:ok, %{accepted: false, reason: :compiled_collision_blocked}}, ^state} =
      MapServer.handle_call({:station_walk, 11, 1, packet}, nil, state)

    complete = fn generation -> fn _ ->
      {:ok, {%{complete: true, node_id: rock.id, generation: generation}, nil}}
    end end
    assert {:reply, {:ok, _}, state} =
      MapServer.handle_call({:surface_equipment_preview, 11, 1, complete.(2), :cut}, nil, state)
    assert {:reply, {:ok, %{accepted: false}}, ^state} =
      MapServer.handle_call({:station_walk, 11, 1, packet}, nil, state)
    assert {:reply, {:ok, _}, state} =
      MapServer.handle_call({:surface_equipment_preview, 11, 1, complete.(3), :cut}, nil, state)
    assert {:reply, {:ok, %{accepted: true}}, state} =
      MapServer.handle_call({:station_walk, 11, 1, packet}, nil, state)
    assert {:reply, {:ok, %{accepted: false, reason: :compiled_collision_blocked}}, ^state} =
      MapServer.handle_call({:station_walk, 22, 2, packet}, nil, state)
  end

end
