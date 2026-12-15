defmodule Core.Industry.Extraction do
  @moduledoc """
  One authoritative extraction pulse, never a time-based catch-up.
  The world owns pulse scheduling, session validation, resource availability
  and the tool condition. Persist the grant and any depletion together.
  """
  alias Core.Industry.Anchor
  alias Core.Inventory.{Catalog, Container, Entry}

  @enforce_keys [:anchor, :resource_id, :tool_id, :units_per_pulse]
  defstruct [:anchor, :resource_id, :tool_id, :units_per_pulse]

  def extract(%__MODULE__{} = deposit, %Container{} = inventory, facts, entry_id, catalog)
      when is_map(facts) do
    with %Anchor{kind: :deposit} <- deposit.anchor,
         true <- Anchor.accessible?(deposit.anchor, facts),
         true <- facts[:active_extraction] == true,
         :ok <- Container.validate(inventory, catalog),
         true <- Enum.any?(inventory.entries, fn entry ->
           entry.item_id == deposit.tool_id and entry.slot != nil and entry.condition > 0
         end),
         {:ok, item} <- Catalog.fetch(deposit.resource_id, catalog),
         true <- item.category == :material,
         true <- is_integer(deposit.units_per_pulse) and deposit.units_per_pulse > 0,
         available when is_integer(available) and available > 0 <- facts[:available_units],
         quantity = min(deposit.units_per_pulse, min(available, item.stack_limit)),
         {:ok, used} <- Container.usage(inventory, catalog),
         quantity = min(quantity, div(inventory.mass_limit_g - used.mass_g, item.mass_g)),
         quantity = min(quantity, div(inventory.volume_limit_ml - used.volume_ml, item.volume_ml)),
         true <- quantity > 0,
         entry = %Entry{id: entry_id, item_id: item.id, quantity: quantity},
         {:ok, updated} <- Container.add(inventory, entry, catalog) do
      {:ok, updated, quantity}
    else
      {:error, _} = error -> error
      _ -> {:error, :extraction_unavailable}
    end
  end

  def extract(_, _, _, _, _), do: {:error, :extraction_unavailable}
end
