defmodule Core.Skills.Discipline do
  @moduledoc """
  A field of personal competency, advanced by doing that discipline's own work.

  Disciplines are independent and non-convertible. There is no general
  experience pool, no character level, and no transfer between fields: a
  skilled metallurgist is not thereby a pilot, and practice at mining never
  becomes competency at chemistry.

  `max_level` is a structural ceiling so that every benefit derived from a
  competency is bounded. It is not an approved balance figure; advancement
  curves, ceilings and training mechanics are still to be reviewed.
  """

  @enforce_keys [:id, :name, :summary]
  defstruct [:id, :name, :summary, max_level: 10]

  @type t :: %__MODULE__{
          id: atom(),
          name: String.t(),
          summary: String.t(),
          max_level: pos_integer()
        }
end
