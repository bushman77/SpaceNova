defmodule Core.World.GatewayBuildingsTest do
  use ExUnit.Case, async: false

  alias Core.World.{CompiledCollision, CompiledSurface, EarthArrival, StationAttendants}

  @sha "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"

  setup do
    CompiledSurface.clear()
    on_exit(fn -> CompiledSurface.clear() end)
    :ok
  end

  defp triangle(points) do
    for {x, y, z} <- points, into: <<>> do
      <<x::little-float-32, y::little-float-32, z::little-float-32>>
    end
  end

  defp wall(left, right, z) do
    triangle([{left, 0.2, z}, {right, 0.2, z}, {left, 2.79, z}]) <>
      triangle([{right, 0.2, z}, {right, 2.79, z}, {left, 2.79, z}])
  end

  defp commission(sha, obstruction) do
    digest = Base.decode16!(sha, case: :lower)

    floor =
      for y <- [0.0, 0.2], into: <<>> do
        triangle([{-64.0, y, -64.0}, {64.0, y, -64.0}, {-64.0, y, 64.0}]) <>
          triangle([{64.0, y, -64.0}, {64.0, y, 64.0}, {-64.0, y, 64.0}])
      end

    cell =
      floor <> wall(-16.2875, -15.3175, -11.295) <> wall(-15.3175, -14.3475, -11.295) <>
        wall(-19.0, -16.2875, -11.295) <> obstruction

    count = div(byte_size(cell), 36)
    offsets = for i <- 0..4, into: <<>>, do: <<(count * i)::little-32>>

    data =
      <<"SNC1", 64::little-32, -1::little-signed-32, -1::little-signed-32, 2::little-32,
        2::little-32, (4 * count)::little-32, digest::binary, offsets::binary,
        (:binary.copy(cell, 4))::binary>>

    {:ok, index} = CompiledCollision.decode(data, digest)

    CompiledSurface.commission(%{
      manifest: %{"region_id" => EarthArrival.region_id(), "archive" => %{"sha256" => sha}},
      collision: index
    })
  end

  test "the commissioned terminal opens only its leaves and supports the return shuttle inside" do
    assert :ok = commission(@sha, <<>>)
    assert map_size(CompiledSurface.current().gateway_posts) == 4
    assert CompiledSurface.clear_step?(-15.3, -10.9, -15.3, -11.7)
    refute CompiledSurface.clear_step?(-17.0, -10.9, -17.0, -11.7)
    [shuttle | _] = StationAttendants.public(EarthArrival.region_id())
    assert_in_delta shuttle.ground_y, 0.2, 0.00001
    pose = %{EarthArrival.arrival() | x: -16.5, z: -14.0}

    assert {:ok, _} =
             StationAttendants.talk(EarthArrival.region_id(), pose, %{}, "return_shuttle", "return_orbit")
  end

  test "an obstruction preserves the return service at the pad" do
    assert :ok = commission(@sha, wall(-17.0, -14.0, -12.0))
    refute Map.has_key?(CompiledSurface.current().gateway_posts, "return_shuttle")
    assert [%{id: "return_shuttle", x: 0.0, z: 0.0} | _] =
             StationAttendants.public(EarthArrival.region_id())
  end

  test "another revision retains its original collision and surface roster" do
    assert :ok = commission(String.duplicate("0", 64), <<>>)
    refute CompiledSurface.clear_step?(-15.3, -10.9, -15.3, -11.7)
    assert [%{id: "return_shuttle"}] = StationAttendants.public(EarthArrival.region_id())
  end
end
