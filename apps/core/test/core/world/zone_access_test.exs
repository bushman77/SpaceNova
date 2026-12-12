defmodule Core.World.ZoneAccessTest do
  use ExUnit.Case, async: true
  alias Core.World.ZoneAccess
  @region "sol:surface:earth:arrival_site"
  @release %{status: :published, revision: 1, format: :eqg,
             bounds_m: {-8000.0, 8000.0, -8000.0, 8000.0}}

  test "geographic presence and every prepublication status deny access" do
    assert ZoneAccess.authorize(%{}, @region, 0, 8) == {:error, :zone_unavailable}
    for status <- [:undeveloped, :draft, :compiled, :validated, :retired] do
      assert ZoneAccess.authorize(%{@region => %{@release | status: status}}, @region, 0, 8) ==
               {:error, :zone_unavailable}
    end
    assert ZoneAccess.published_registry() == %{}
  end

  test "trusted publication authorizes only its actual regional footprint" do
    registry = %{@region => @release}
    assert ZoneAccess.authorize(registry, @region, 0, 8) == :ok
    assert ZoneAccess.authorize(registry, @region, 8000, -8000) == :ok
    assert ZoneAccess.authorize(registry, @region, 8000.01, 0) == {:error, :zone_unavailable}
    assert ZoneAccess.authorize(registry, "earth/pz/L5/0/21", 0, 8) == {:error, :zone_unavailable}
    assert ZoneAccess.authorize(registry, @region, "0", 8) == {:error, :zone_unavailable}
  end

  test "malformed and non-EQG releases deny access" do
    for release <- [%{@release | revision: 0}, %{@release | format: :glb},
                    %{@release | bounds_m: {10, -10, -5, 5}}, %{}] do
      assert ZoneAccess.authorize(%{@region => release}, @region, 0, 0) == {:error, :zone_unavailable}
    end
  end
end
