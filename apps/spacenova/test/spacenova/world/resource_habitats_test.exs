defmodule SpaceNova.World.ResourceHabitatsTest do
  use ExUnit.Case, async: true
  alias SpaceNova.World.ResourceHabitats

  test "nearby sites retain stable identity and per-material cooldown" do
    doc=%{"schema"=>"spacenova.resource_habitats.v1","archive_sha256"=>"fixture","cell_m"=>48,"nodes"=>[
      %{"id"=>"hab-v1-plant_fibre-2_2","item"=>"plant_fibre","x"=>100.0,"z"=>100.0},
      %{"id"=>"hab-v1-granite-20_20","item"=>"granite","x"=>970.0,"z"=>970.0}]}
    assert {:ok,grid}=ResourceHabitats.decode(doc,"fixture")
    assert [{"hab-v1-plant_fibre-2_2","plant_fibre",4,100.0,100.0}]=ResourceHabitats.nearby(grid,%{x: 100.0,z: 100.0})
    assert ResourceHabitats.nearby(grid,%{x: 500.0,z: 500.0})==[]
    assert ResourceHabitats.cooldown("branch")==120
    assert ResourceHabitats.cooldown("granite")==300
    assert {:error,_}=ResourceHabitats.decode(doc,"other")
    assert {:error,_}=ResourceHabitats.decode(%{doc|"nodes"=>doc["nodes"]++doc["nodes"]},"fixture")
  end
end
