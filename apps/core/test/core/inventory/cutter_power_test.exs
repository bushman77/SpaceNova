defmodule Core.Inventory.CutterPowerTest do
  use ExUnit.Case, async: true
  alias Core.Inventory.{CutterPower, Entry}

  test "pack must be equipped, functional and sufficiently charged" do
    cutter = %Entry{id: "c", item_id: "basic_cutter", quantity: 1, slot: "primary"}
    pack = %Entry{id: "p", item_id: "basic_power_pack", quantity: 1, slot: "power_pack"}
    assert {:error, :cutter_required} = CutterPower.ready([pack])
    assert {:error, :power_pack_required} = CutterPower.ready([cutter,%{pack | slot: nil}])
    assert {:error, :power_pack_required} = CutterPower.ready([cutter,%{pack | condition: 0}])
    assert {:error, :power_pack_depleted} = CutterPower.ready([cutter,%{pack | charge_j: 0}])
    assert {:error, :cutter_required} = CutterPower.ready([%{cutter | slot: nil},pack])
    assert {:error, :cutter_required} = CutterPower.ready([cutter,pack],"secondary")
    assert {:ok, ^pack} = CutterPower.ready([%{cutter | slot: "secondary"},pack],"secondary")
    assert {:ok, ^pack} = CutterPower.ready([cutter,pack])
    assert CutterPower.charge(pack) == 60_000
    refute CutterPower.valid_charge?(%{pack | charge_j: 60_001})
    refute CutterPower.valid_charge?(%{cutter | charge_j: 1})
  end
end
