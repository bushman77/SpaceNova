defmodule Core.Capability.Requirements do
  @moduledoc """
  What one thing demands of whoever owns, uses, mends or makes it.

  The same shape describes an environmental suit, a mining laser, a rover, a
  refinery and a spacecraft, because section 5 applies the same principle to all
  of them: ownership, use, repair and manufacture are independent, and a thing
  that confers protection confers it to whoever is wearing it regardless of what
  they understand about it.

  ## What is deliberately not here

  There is no requirement to own or to receive an item's benefit. Section 5 is
  explicit that research must not gate basic ownership or use merely to enforce
  progression, so this struct provides no field capable of expressing that. A
  suit protects its wearer. That is what a suit is for.

  `operating_skills` exists because section 5 allows operation-specific training
  "where genuinely justified" for complex machinery. It is empty by default and
  should stay empty for anything a person could reasonably figure out. The
  moment it is populated across the board it has become the disguised character
  level the same section forbids, so it carries `operating_note` to record the
  justification alongside the requirement.

  * `slot` - the equipment slot this occupies, or `nil` if it is not worn
  * `operating_skills` - competency genuinely needed to operate this safely
  * `operating_note` - why that requirement is justified
  * `manufacture` - what building one takes
  * `repair` - what mending one takes
  * `tradeable` - whether ownership may be transferred at all
  """

  alias Core.Capability.Step

  @enforce_keys [:id, :category]
  defstruct [
    :id,
    :category,
    :slot,
    :operating_note,
    operating_skills: %{},
    manufacture: nil,
    repair: nil,
    tradeable: true
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          category: atom(),
          slot: atom() | nil,
          operating_note: String.t() | nil,
          operating_skills: %{optional(atom()) => non_neg_integer()},
          manufacture: Step.t() | nil,
          repair: Step.t() | nil,
          tradeable: boolean()
        }

  @doc """
  Whether this thing can be manufactured by pilots at all.

  `nil` means no: a derelict's alien reactor may be ownable, repairable and
  flyable without anyone in human space knowing how to build one. That is a
  legitimate and useful state, not missing data.
  """
  @spec manufacturable?(t()) :: boolean()
  def manufacturable?(%__MODULE__{manufacture: %Step{}}), do: true
  def manufacturable?(%__MODULE__{}), do: false

  @doc "Whether this thing can be repaired by pilots at all."
  @spec repairable?(t()) :: boolean()
  def repairable?(%__MODULE__{repair: %Step{}}), do: true
  def repairable?(%__MODULE__{}), do: false
end
