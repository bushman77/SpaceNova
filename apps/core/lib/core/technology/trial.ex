defmodule Core.Technology.Trial do
  @moduledoc """
  Pure research lifecycle. All events are server-confirmed experimental
  results, not UI commands or elapsed offline time. A technology is acquired
  only after ordered analysis, prototype construction and validation.
  """

  @stages ["analysis", "prototype", "validation"]

  def initial, do: "analysis"

  def advance("analysis", :sample_analyzed), do: {:ok, "prototype"}
  def advance("prototype", :prototype_built), do: {:ok, "validation"}
  def advance("validation", :prototype_validated), do: {:ok, "acquired"}
  def advance(stage, _event) when stage in @stages, do: {:error, :unexpected_result}
  def advance(_, _), do: {:error, :trial_not_active}
end
