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
  test "a deterministic subset of rocky sites near woodland becomes iron ore" do
    doc=%{"schema"=>"spacenova.resource_habitats.v1","archive_sha256"=>"fixture","cell_m"=>48,"nodes"=>[
      %{"id"=>"hab-v1-granite-4_4","item"=>"granite","x"=>200.0,"z"=>200.0},
      %{"id"=>"hab-v1-branch-4_4","item"=>"branch","x"=>205.0,"z"=>210.0},
      %{"id"=>"hab-v1-granite-8_8","item"=>"granite","x"=>400.0,"z"=>400.0}]}
    assert {:ok,grid}=ResourceHabitats.decode(doc,"fixture")
    near=ResourceHabitats.nearby(grid,%{x: 200.0,z: 200.0})
    assert {"hab-v1-iron_ore-4_4","iron_ore",2,200.0,200.0} in near
    refute Enum.any?(near,&(elem(&1,1)=="granite"))
    assert [{"hab-v1-granite-8_8","granite",12,400.0,400.0}]=
      ResourceHabitats.nearby(grid,%{x: 400.0,z: 400.0})
  end
  test "loose granite yields one by hand and a full deposit yields twelve" do
    doc=%{"schema"=>"spacenova.resource_habitats.v1","archive_sha256"=>"fixture","cell_m"=>48,"nodes"=>[
      %{"id"=>"hab-v1-granite-1_0","item"=>"granite","x"=>90.0,"z"=>20.0},
      %{"id"=>"hab-v1-granite-2_0","item"=>"granite","x"=>110.0,"z"=>20.0}]}
    assert {:ok,grid}=ResourceHabitats.decode(doc,"fixture")
    near=ResourceHabitats.nearby(grid,%{x: 90.0,z: 20.0})
    assert {"hab-v1-loose_granite-1_0","granite",1,90.0,20.0} in near
    assert {"hab-v1-granite-2_0","granite",12,110.0,20.0} in near
    refute Enum.any?(near,&(elem(&1,0)=="hab-v1-granite-1_0"))
    assert {:ok,^grid}=ResourceHabitats.decode(doc,"fixture")
  end
end
