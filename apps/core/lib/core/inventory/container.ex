defmodule Core.Inventory.Container do
  @moduledoc """
  Pure inventory rules shared by personal, vehicle and industrial storage.
  Equipping does not remove mass or volume. Transfers preserve condition and
  cannot move an equipped item. Callers must authorize and persist atomically.
  """
  alias Core.Inventory.{Catalog, Entry}

  @enforce_keys [:mass_limit_g, :volume_limit_ml]
  defstruct [:mass_limit_g, :volume_limit_ml, entries: []]

  def usage(%__MODULE__{entries: entries}, catalog) do
    Enum.reduce_while(entries, {:ok, %{mass_g: 0, volume_ml: 0}}, fn entry, {:ok, total} ->
      case definition(entry, catalog) do
        {:ok, item} ->
          {:cont,
           {:ok,
            %{
              mass_g: total.mass_g + item.mass_g * entry.quantity,
              volume_ml: total.volume_ml + item.volume_ml * entry.quantity
            }}}

        error ->
          {:halt, error}
      end
    end)
  end

  def validate(%__MODULE__{} = container, catalog) do
    ids = Enum.map(container.entries, & &1.id)
    slots = container.entries |> Enum.map(& &1.slot) |> Enum.reject(&is_nil/1)

    with true <- valid_limit?(container.mass_limit_g) and valid_limit?(container.volume_limit_ml),
         true <- length(ids) == length(Enum.uniq(ids)),
         true <- length(slots) == length(Enum.uniq(slots)),
         {:ok, usage} <- usage(container, catalog),
         true <- usage.mass_g <= container.mass_limit_g and
                   usage.volume_ml <= container.volume_limit_ml do
      :ok
    else
      false -> {:error, :invalid_or_over_capacity}
      error -> error
    end
  end

  def add(%__MODULE__{} = container, %Entry{} = entry, catalog) do
    with :ok <- validate(container, catalog),
         true <- is_nil(entry.slot),
         updated = %{container | entries: [entry | container.entries]},
         :ok <- validate(updated, catalog) do
      {:ok, updated}
    else
      false -> {:error, :already_equipped}
      error -> error
    end
  end

  @doc "Merge loose material stacks with identical condition, respecting stack limits."
  def compact_materials(%__MODULE__{} = container, catalog) do
    with :ok <- validate(container, catalog) do
      entries = Enum.reduce(container.entries, [], fn entry, acc ->
        case Catalog.fetch(entry.item_id, catalog) do
          {:ok, %{category: :material, stack_limit: limit}} when is_nil(entry.slot) ->
            {updated, left} = Enum.map_reduce(acc, entry.quantity, fn existing, left ->
              if existing.item_id == entry.item_id and existing.condition == entry.condition and
                   is_nil(existing.slot) do
                moved = min(left, limit - existing.quantity)
                {%{existing | quantity: existing.quantity + moved}, left - moved}
              else
                {existing, left}
              end
            end)
            if left == 0, do: updated, else: updated ++ [%{entry | quantity: left}]
          _ -> acc ++ [entry]
        end
      end)
      {:ok, %{container | entries: entries}}
    end
  end

  @doc "Consume loose usable materials without mutating the original container."
  def consume_materials(%__MODULE__{} = container, quantities, catalog) when is_map(quantities) do
    with :ok <- validate(container, catalog),
         true <- Enum.all?(quantities, fn {id, count} ->
           is_integer(count) and count > 0 and
             match?({:ok, %{category: :material}}, Catalog.fetch(id, catalog))
         end) do
      {entries, remaining} = Enum.map_reduce(container.entries, quantities, fn entry, needs ->
        amount = if is_nil(entry.slot) and entry.condition > 0,
          do: min(entry.quantity, Map.get(needs, entry.item_id, 0)), else: 0
        needs = if amount > 0, do: Map.update!(needs, entry.item_id, &(&1 - amount)), else: needs
        {%{entry | quantity: entry.quantity - amount}, needs}
      end)
      if Enum.all?(remaining, fn {_, left} -> left == 0 end),
        do: {:ok, %{container | entries: Enum.reject(entries, &(&1.quantity == 0))}},
        else: {:error, :insufficient_materials}
    else
      false -> {:error, :invalid_materials}
      error -> error
    end
  end

  def equip(container, entry_id, catalog, requested_slot \\ nil)

  def equip(%__MODULE__{} = container, entry_id, catalog, requested_slot) do
    with :ok <- validate(container, catalog),
         {:ok, entry} <- fetch(container, entry_id),
         {:ok, item} <- definition(entry, catalog),
         {:ok, slot} <- equip_slot(item, requested_slot),
         true <- entry.quantity == 1,
         false <- Enum.any?(container.entries, &(&1.slot == slot and &1.id != entry_id)) do
      {:ok, replace(container, %{entry | slot: slot})}
    else
      true -> {:error, :slot_occupied}
      false -> {:error, :invalid_entry}
      error -> error
    end
  end

  defp equip_slot(item, requested_slot) do
    slots = Core.Inventory.ItemDefinition.equipment_slots(item)
    cond do
      slots == [] -> {:error, :not_equippable}
      is_nil(requested_slot) and not is_nil(item.requirements.slot) -> {:ok, hd(slots)}
      is_nil(requested_slot) -> {:error, :slot_required}
      requested_slot in slots -> {:ok, requested_slot}
      true -> {:error, :incompatible_slot}
    end
  end

  def unequip(%__MODULE__{} = container, entry_id, catalog) do
    with :ok <- validate(container, catalog),
         {:ok, entry} <- fetch(container, entry_id) do
      {:ok, replace(container, %{entry | slot: nil})}
    end
  end

  @doc "Move a whole stack or split it using a new server-generated ID."
  def transfer(source, destination, entry_id, quantity, split_id, catalog)
      when is_integer(quantity) and quantity > 0 do
    with :ok <- validate(source, catalog),
         :ok <- validate(destination, catalog),
         {:ok, entry} <- fetch(source, entry_id),
         true <- is_nil(entry.slot),
         true <- quantity <= entry.quantity,
         {:ok, remaining, moved} <- split(source, entry, quantity, split_id),
         {:ok, updated} <- add(destination, moved, catalog) do
      {:ok, remaining, updated}
    else
      false -> {:error, :invalid_transfer}
      error -> error
    end
  end

  def transfer(_, _, _, _, _, _), do: {:error, :invalid_quantity}

  defp split(source, entry, quantity, _split_id) when quantity == entry.quantity do
    {:ok, %{source | entries: Enum.reject(source.entries, &(&1.id == entry.id))}, entry}
  end

  defp split(source, entry, quantity, split_id) do
    if is_binary(split_id) and String.trim(split_id) != "" and
         not Enum.any?(source.entries, &(&1.id == split_id)) do
      {:ok, replace(source, %{entry | quantity: entry.quantity - quantity}),
       %{entry | id: split_id, quantity: quantity}}
    else
      {:error, :invalid_split_id}
    end
  end

  defp fetch(container, id) do
    case Enum.find(container.entries, &(&1.id == id)) do
      nil -> {:error, :entry_not_found}
      entry -> {:ok, entry}
    end
  end

  defp replace(container, entry) do
    %{container | entries: Enum.map(container.entries, fn old ->
      if old.id == entry.id, do: entry, else: old
    end)}
  end

  defp definition(%Entry{} = entry, catalog) do
    with true <- is_binary(entry.id) and String.trim(entry.id) != "",
         {:ok, item} <- Catalog.fetch(entry.item_id, catalog),
         true <- is_integer(entry.quantity) and entry.quantity in 1..item.stack_limit,
         true <- is_integer(entry.condition) and entry.condition in 0..10_000,
         true <- Core.Inventory.CutterPower.valid_charge?(entry),
         true <- is_nil(entry.slot) or
                   (entry.quantity == 1 and entry.slot in Core.Inventory.ItemDefinition.equipment_slots(item)) do
      {:ok, item}
    else
      _ -> {:error, :invalid_entry}
    end
  end

  defp definition(_, _), do: {:error, :invalid_entry}
  defp valid_limit?(value), do: is_integer(value) and value >= 0
end
