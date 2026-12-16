defmodule Core.Inventory.Catalog do
  @moduledoc """
  Personal and industrial item definitions, separate from the legacy ship
  equipment catalog. No player holdings are stored here.

  The default includes provisional Groundside materials so persisted
  local playtest stacks remain recognizable after restart. Supply definitions through :core, :inventory_catalog. Call
  validate/1 before commissioning a configured catalog.
  """

  alias Core.Inventory.ItemDefinition

  @spec all() :: [ItemDefinition.t()]
  def all, do: Application.get_env(:core, :inventory_catalog, Core.Inventory.GroundsideMaterials.all() ++ Core.Inventory.PersonalCraft.items())

  @spec fetch(term(), [ItemDefinition.t()]) :: {:ok, ItemDefinition.t()} | :error
  def fetch(id, definitions \\ all())

  def fetch(id, definitions) when is_binary(id) and is_list(definitions) do
    case validate(definitions) do
      :ok ->
        case Enum.find(definitions, &(&1.id == id)) do
          nil -> :error
          item -> {:ok, item}
        end

      {:error, _problems} ->
        :error
    end
  end

  def fetch(_id, _definitions), do: :error

  @doc "Reject malformed definitions and duplicate IDs, independent of ordering."
  @spec validate(term()) :: :ok | {:error, [tuple()]}
  def validate(definitions) when is_list(definitions) do
    {items, foreign} = Enum.split_with(definitions, &match?(%ItemDefinition{}, &1))

    invalid =
      Enum.flat_map(items, fn item ->
        case ItemDefinition.validate(item) do
          :ok -> []
          {:error, reasons} -> Enum.map(reasons, &{:invalid_definition, item.id, &1})
        end
      end)

    duplicates =
      items
      |> Enum.frequencies_by(& &1.id)
      |> Enum.filter(fn {_id, count} -> count > 1 end)
      |> Enum.map(fn {id, _count} -> {:duplicate_id, id} end)

    problems =
      (invalid ++ duplicates ++ Enum.map(foreign, &{:not_a_definition, inspect(&1)}))
      |> Enum.uniq()
      |> Enum.sort()

    case problems do
      [] -> :ok
      problems -> {:error, problems}
    end
  end

  def validate(_definitions), do: {:error, [{:not_a_catalog, :expected_a_list}]}
end
