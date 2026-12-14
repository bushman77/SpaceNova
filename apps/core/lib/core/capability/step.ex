defmodule Core.Capability.Step do
  @moduledoc """
  What making or mending something actually takes.

  A step is the requirement side of one industrial action: manufacturing a
  thing, or repairing it. The two are separate because knowing how to build
  something and knowing how to fix it are separate competencies, and the game
  direction treats them as separate capabilities throughout.

  Every field is a requirement on the pilot or on the world, never on a
  character level. There is deliberately no `required_level` and no
  `min_rank`: a step is satisfied by holding specific knowledge, specific
  competency, a specific facility and specific materials, or it is not
  satisfied at all.

  * `technologies` - technology ids that must be researched
  * `skills` - minimum competency per discipline
  * `facility` - the machine the work must be done at, or `nil`
  * `materials` - item ids and quantities consumed
  * `tools` - item ids that must be held but are not consumed
  """

  defstruct technologies: [],
            skills: %{},
            facility: nil,
            materials: %{},
            tools: []

  @type t :: %__MODULE__{
          technologies: [String.t()],
          skills: %{optional(atom()) => non_neg_integer()},
          facility: atom() | nil,
          materials: %{optional(String.t()) => pos_integer()},
          tools: [String.t()]
        }

  @doc """
  Whether this step requires anything at all.

  An empty step means the action needs no knowledge, no competency, no facility
  and no materials. That is a meaningful answer for something trivially
  repairable, and a suspicious one for a reactor, which is why callers can ask.
  """
  @spec trivial?(t()) :: boolean()
  def trivial?(%__MODULE__{} = step) do
    step.technologies == [] and map_size(step.skills) == 0 and is_nil(step.facility) and
      map_size(step.materials) == 0 and step.tools == []
  end
end
