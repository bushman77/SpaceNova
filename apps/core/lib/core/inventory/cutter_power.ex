defmodule Core.Inventory.CutterPower do
  @moduledoc "Provisional integer energy budget for the introductory mining cutter."
  @capacity 60_000
  @cost 6_000
  @duration_ms 3_000
  @output_w 2_000

  def capacity, do: @capacity
  def cost, do: @cost
  def duration_ms, do: @duration_ms
  def output_w, do: @output_w

  def valid_charge?(%{charge_j: nil}), do: true
  def valid_charge?(%{item_id: "basic_power_pack", quantity: 1, charge_j: charge}),
    do: is_integer(charge) and charge in 0..@capacity
  def valid_charge?(_), do: false

  # Old and newly assembled packs begin at full charge; nil is the
  # unspent initial state, not a value which a client may reset.
  def charge(%{item_id: "basic_power_pack", charge_j: nil}), do: @capacity
  def charge(%{item_id: "basic_power_pack", charge_j: charge}), do: charge

  def equipped_pack(entries) do
    Enum.find(entries, &(&1.item_id == "basic_power_pack" and
      &1.slot == "power_pack" and &1.condition > 0 and valid_charge?(&1)))
  end

  def cutter(entries, slot) when slot in ["primary", "secondary"] do
    Enum.find(entries, &(&1.item_id == "basic_cutter" and &1.slot == slot and &1.condition > 0))
  end
  def cutter(_, _), do: nil

  def ready(entries, slot \\ "primary") do
    cutter = cutter(entries, slot)
    pack = equipped_pack(entries)
    cond do
      is_nil(cutter) -> {:error, :cutter_required}
      is_nil(pack) -> {:error, :power_pack_required}
      charge(pack) < @cost -> {:error, :power_pack_depleted}
      true -> {:ok, pack}
    end
  end

  def status(entries) do
    pack = equipped_pack(entries)
    slots = Map.new(["primary", "secondary"], fn slot ->
      entry = Enum.find(entries, &(&1.slot == slot))
      name = if entry do
        case Core.Inventory.Catalog.fetch(entry.item_id) do
          {:ok, item} -> item.name
          :error -> entry.item_id
        end
      end
      reason = case ready(entries, slot) do
        {:ok, _} -> nil
        {:error, why} -> why
      end
      status = %{ready: is_nil(reason), reason: reason, name: name,
        item_id: if(entry, do: entry.item_id, else: nil)}
      status =
        if entry && entry.item_id == "construction_projector" do
          projector_reason = cond do
            entry.condition <= 0 -> :projector_damaged
            is_nil(pack) -> :power_pack_required
            charge(pack) <= 0 -> :power_pack_depleted
            true -> nil
          end
          Map.merge(status, %{projector_ready: is_nil(projector_reason), projector_reason: projector_reason})
        else
          status
        end
      {slot, status}
    end)
    %{slots: slots, charge_j: if(pack, do: charge(pack), else: nil),
      capacity_j: @capacity, cost_j: @cost, duration_ms: @duration_ms, output_w: @output_w}
  end
end
