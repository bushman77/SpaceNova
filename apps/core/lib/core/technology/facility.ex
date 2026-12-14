defmodule Core.Technology.Facility do
  @moduledoc """
  The kinds of facility a research step can require.

  A facility is a physical, owned, powered machine installed somewhere a pilot
  can reach. Requiring one is how research stays attached to the industrial
  game rather than becoming a menu selection: a physics laboratory must be
  manufactured, placed, powered and kept in condition before the research it
  gates can begin.

  These identities are proposed, not approved content. They exist so the
  technology catalog can be validated against a closed set today, and so a
  typo in a facility name fails at catalog validation instead of at runtime
  when a pilot tries to research something.

  Override the complete list with `config :core, :research_facilities, ids`.
  """

  @default_facilities [
    :research_bench,
    :chemical_laboratory,
    :metallurgical_laboratory,
    :biological_laboratory,
    :physics_laboratory,
    :aerospace_laboratory,
    :experimental_test_facility,
    :containment_laboratory
  ]

  @spec all() :: [atom()]
  def all do
    Application.get_env(:core, :research_facilities, @default_facilities)
  end

  @doc "Whether `id` names a known facility. `nil` means no facility is required."
  @spec facility?(term(), [atom()]) :: boolean()
  def facility?(id, facilities \\ all())
  def facility?(nil, _facilities), do: true
  def facility?(id, facilities) when is_atom(id), do: id in facilities
  def facility?(_id, _facilities), do: false
end
