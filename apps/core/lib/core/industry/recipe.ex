defmodule Core.Industry.Recipe do
  @moduledoc """
  An industrial batch: input quantities, output quantities and the existing
  capability requirements. Duration and job scheduling are deliberately not
  encoded in this pure settlement operation.
  """
  alias Core.Capability
  alias Core.Capability.{Holder, Requirements, Step}
  alias Core.Inventory.{Catalog, Container, Entry}

  @enforce_keys [:id, :requirements, :outputs]
  defstruct [:id, :requirements, :outputs]

  def validate(%__MODULE__{id: id, requirements: %Requirements{
        id: requirement_id, manufacture: %Step{} = step
      }, outputs: outputs}, catalog) do
    with true <- is_binary(id) and String.trim(id) != "" and id == requirement_id,
         true <- is_atom(step.facility) and not is_nil(step.facility),
         true <- is_map(step.materials) and map_size(step.materials) > 0,
         true <- is_map(outputs) and map_size(outputs) > 0,
         true <- valid_quantities?(step.materials, catalog),
         true <- valid_quantities?(outputs, catalog) do
      :ok
    else
      _ -> {:error, :invalid_recipe}
    end
  end

  def validate(_, _), do: {:error, :invalid_recipe}

  @doc """
  Execute one batch purely. The holder supplies server-owned skills, research
  and accessible facilities. Material counts and tools come from the actual
  input storage, not from the caller's claimed counts. The output ID supplier
  is server-owned. Persist the result and a once-only job receipt atomically.
  """
  def settle(%__MODULE__{} = recipe, %Container{} = input, %Container{} = output,
             %Holder{} = holder, catalog, new_id) when is_function(new_id, 0) do
    with :ok <- validate(recipe, catalog),
         :ok <- Container.validate(input, catalog),
         :ok <- Container.validate(output, catalog),
         true <- MapSet.disjoint?(MapSet.new(input.entries, & &1.id),
                                 MapSet.new(output.entries, & &1.id)),
         holder = with_inventory(holder, input),
         %{allowed?: true} <- Capability.assess(:manufacture, recipe.requirements, holder),
         {:ok, next_input} <- consume(input, recipe.requirements.manufacture.materials),
         {:ok, next_output} <- produce(output, recipe.outputs, catalog, new_id) do
      {:ok, next_input, next_output}
    else
      %{missing: reasons} -> {:error, {:requirements, reasons}}
      {:error, _} = error -> error
      _ -> {:error, :invalid_batch}
    end
  end

  def settle(_, _, _, _, _, _), do: {:error, :invalid_batch}

  defp valid_quantities?(quantities, catalog) do
    Enum.all?(quantities, fn {id, quantity} ->
      is_integer(quantity) and quantity > 0 and quantity <= 10_000 and
        match?({:ok, _}, Catalog.fetch(id, catalog))
    end)
  end

  defp with_inventory(holder, input) do
    entries = Enum.filter(input.entries, &(&1.slot == nil and &1.condition > 0))

    quantities = Enum.reduce(entries, %{}, fn entry, acc ->
      Map.update(acc, entry.item_id, entry.quantity, &(&1 + entry.quantity))
    end)

    %{holder | materials: quantities, owned: Map.new(entries, &{&1.id, &1.item_id})}
  end

  defp consume(input, quantities) do
    {remaining, needed} =
      input.entries
      |> Enum.sort_by(& &1.id)
      |> Enum.map_reduce(quantities, fn entry, needs ->
        requested = Map.get(needs, entry.item_id, 0)
        used = if entry.slot == nil and entry.condition > 0,
          do: min(requested, entry.quantity), else: 0

        {%{entry | quantity: entry.quantity - used},
         Map.put(needs, entry.item_id, requested - used)}
      end)

    if Enum.all?(needed, fn {_id, left} -> left == 0 end) do
      {:ok, %{input | entries: Enum.reject(remaining, &(&1.quantity == 0))}}
    else
      {:error, :insufficient_materials}
    end
  end

  defp produce(output, quantities, catalog, new_id) do
    quantities
    |> Enum.sort()
    |> Enum.reduce_while({:ok, output}, fn {id, count}, {:ok, current} ->
      {:ok, item} = Catalog.fetch(id, catalog)

      case add_stacks(current, item, count, catalog, new_id) do
        {:ok, updated} -> {:cont, {:ok, updated}}
        error -> {:halt, error}
      end
    end)
  end

  defp add_stacks(output, _item, 0, _catalog, _new_id), do: {:ok, output}

  defp add_stacks(output, item, count, catalog, new_id) do
    quantity = min(count, item.stack_limit)
    entry = %Entry{id: new_id.(), item_id: item.id, quantity: quantity}

    with {:ok, updated} <- Container.add(output, entry, catalog) do
      add_stacks(updated, item, count - quantity, catalog, new_id)
    end
  end
end
