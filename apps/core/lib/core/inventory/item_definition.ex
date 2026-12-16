defmodule Core.Inventory.ItemDefinition do
  @moduledoc """
  Definition of an item carried by a pilot or stored in an inventory.

  This is not a ship loadout entry or an owned item instance. Mass and volume
  are integer units to keep capacity accounting exact. Capability requirements
  use the same model as the rest of the game; they do not grant knowledge.
  """

  alias Core.Capability.Requirements

  @enforce_keys [:id, :name, :category, :mass_g, :volume_ml, :requirements]
  defstruct [:id, :name, :category, :mass_g, :volume_ml, :requirements, stack_limit: 1, held_slots: []]

  @type category :: :equipment | :tool | :material | :component | :consumable
  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          category: category(),
          mass_g: pos_integer(),
          volume_ml: pos_integer(),
          requirements: Requirements.t(),
          stack_limit: pos_integer(),
          held_slots: [String.t()]
        }

  @categories [:equipment, :tool, :material, :component, :consumable]

  @doc "Check structural invariants before a definition can enter a catalog."
  @spec validate(t()) :: :ok | {:error, [atom()]}
  def validate(%__MODULE__{} = item) do
    problems =
      []
      |> check(nonblank?(item.id), :invalid_id)
      |> check(nonblank?(item.name), :invalid_name)
      |> check(item.category in @categories, :invalid_category)
      |> check(positive_integer?(item.mass_g), :invalid_mass)
      |> check(positive_integer?(item.volume_ml), :invalid_volume)
      |> check(positive_integer?(item.stack_limit), :invalid_stack_limit)
      |> check(valid_requirements?(item), :invalid_requirements)
      |> check(valid_held_slots?(item), :invalid_held_slots)
      |> check(valid_stack?(item), :equippable_must_be_individual)

    case problems do
      [] -> :ok
      problems -> {:error, Enum.reverse(problems)}
    end
  end

  defp check(problems, true, _reason), do: problems
  defp check(problems, false, reason), do: [reason | problems]

  defp nonblank?(value), do: is_binary(value) and String.trim(value) != ""
  defp positive_integer?(value), do: is_integer(value) and value > 0

  defp valid_requirements?(%__MODULE__{
         id: id,
         category: category,
         requirements: %Requirements{id: id, category: category, slot: slot}
       }) do
    is_nil(slot) or (is_atom(slot) and slot not in [true, false])
  end

  defp valid_requirements?(_item), do: false

  @doc "Allowed persistent inventory slots; held tools have explicit choices."
  def equipment_slots(%__MODULE__{requirements: %Requirements{slot: slot}}) when not is_nil(slot),
    do: [Atom.to_string(slot)]
  def equipment_slots(%__MODULE__{held_slots: slots}), do: slots

  defp valid_held_slots?(%__MODULE__{held_slots: []}), do: true
  defp valid_held_slots?(%__MODULE__{category: category, requirements: %Requirements{slot: nil},
         held_slots: slots}) when category in [:tool, :equipment] and is_list(slots),
    do: Enum.uniq(slots) == slots and Enum.all?(slots, &(&1 in ["primary", "secondary"]))
  defp valid_held_slots?(_), do: false

  defp valid_stack?(%__MODULE__{requirements: %Requirements{slot: nil}, held_slots: []}), do: true

  defp valid_stack?(%__MODULE__{requirements: %Requirements{}, stack_limit: limit}),
    do: limit == 1

  defp valid_stack?(_item), do: true
end
