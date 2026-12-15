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

  def equip(%__MODULE__{} = container, entry_id, catalog) do
    with :ok <- validate(container, catalog),
         {:ok, entry} <- fetch(container, entry_id),
         {:ok, item} <- definition(entry, catalog),
         slot when not is_nil(slot) <- item.requirements.slot,
         slot = Atom.to_string(slot),
         false <- Enum.any?(container.entries, &(&1.slot == slot and &1.id != entry_id)) do
      {:ok, replace(container, %{entry | slot: slot})}
    else
      nil -> {:error, :not_equippable}
      true -> {:error, :slot_occupied}
      error -> error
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
         true <- is_nil(entry.slot) or
                   (not is_nil(item.requirements.slot) and
                      entry.slot == Atom.to_string(item.requirements.slot)) do
      {:ok, item}
    else
      _ -> {:error, :invalid_entry}
    end
  end

  defp definition(_, _), do: {:error, :invalid_entry}
  defp valid_limit?(value), do: is_integer(value) and value >= 0
end
