defmodule Core.Inventory.Entry do
  @moduledoc "One item instance or homogeneous stack. IDs are server-generated."
  @enforce_keys [:id, :item_id, :quantity]
  defstruct [:id, :item_id, :quantity, :slot, condition: 10_000]

  @type t :: %__MODULE__{
          id: String.t(),
          item_id: String.t(),
          quantity: pos_integer(),
          slot: String.t() | nil,
          condition: 0..10_000
        }
end
