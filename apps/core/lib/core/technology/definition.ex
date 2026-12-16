defmodule Core.Technology.Definition do
  @moduledoc """
  One node in the technology dependency graph.

  A definition describes what must be true before a technology can be
  researched, and what researching it makes possible. It never describes a
  tier, a rank or a position on a ladder: depth in the graph is a consequence
  of prerequisites, not a number anyone assigns.

  ## Prerequisites

  `prerequisites` is an expression, not a flat list, so that genuinely
  different routes to the same knowledge can be described:

      "exotic_alloy_processing"
      {:all_of, ["precision_electronics", "advanced_energy_storage"]}
      {:any_of, ["salvaged_reactor_schematic", "reactor_prototype_validated"]}
      {:all_of, ["metallurgy_fundamentals", {:any_of, ["kiln_access", "orbital_furnace"]}]}

  An empty `{:all_of, []}` is a root: it has no prerequisites and is reachable
  on its own. An empty `{:any_of, []}` is impossible by construction and the
  catalog rejects it, because a node that can never be satisfied is a content
  error rather than a design choice.

  ## Visibility

  `hidden: true` means the technology is not shown until the pilot holds
  evidence for it. Hidden nodes are how a new solar system introduces research
  nobody could have predicted, and they are filtered server-side so an
  undiscovered branch never reaches a client.

  ## Research location

  `system` identifies a technology's origin for presentation. `research_site`
  additionally restricts staged experimental work to a specific system and,
  optionally, a specific body. A nil site preserves legacy unrestricted
  definitions. Acquired knowledge has no location restriction.

  ## Retirement

  `retired: true` marks a technology that is no longer researchable but is
  still recognized. Catalog entries are tombstoned rather than deleted, so
  knowledge a pilot already holds never resolves against a missing id.
  """

  @enforce_keys [:id, :discipline]
  defstruct [
    :id,
    :discipline,
    :required_facility,
    prerequisites: {:all_of, []},
    evidence: [],
    required_skills: %{},
    unlocks: [],
    hidden: false,
    retired: false,
    system: nil,
    research_site: nil
  ]

  @type requirement :: String.t() | {:all_of, [requirement()]} | {:any_of, [requirement()]}

  @type t :: %__MODULE__{
          id: String.t(),
          discipline: atom(),
          required_facility: atom() | nil,
          prerequisites: requirement(),
          evidence: [String.t()],
          required_skills: %{optional(atom()) => non_neg_integer()},
          unlocks: [String.t()],
          hidden: boolean(),
          retired: boolean(),
          system: String.t() | nil,
          research_site: {String.t(), String.t() | nil} | nil
        }
end
