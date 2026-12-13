defmodule SpaceNova.Quest.CombatObjective do
  @moduledoc """
  Contract for personal, server-staged interception objectives.

  This validates an event's identity and success outcome, not the existence
  of an authorized attempt. A trusted world adapter must independently
  verify the durable attempt and authoritative tactical settlement before
  constructing an event. No client endpoint may construct these events.
  """

  alias Core.Universe.StoryTraffic

  def script("following_money_intercept"), do: {:ok, :following_money_intercept}
  def script("leaked_routes_intercept"), do: {:ok, :leaked_routes_intercept}
  def script(_), do: :error

  def valid_binding?(%{script: name} = binding) when map_size(binding) == 1,
    do: match?({:ok, _}, script(name))

  def valid_binding?(_), do: false

  @doc "Validate the identity and phase of an internal combat lifecycle event."
  def valid_event?(kind, binding, pilot_id, "sol", encounter_id,
        %{voyage_number: voyage, outcome: outcome} = result)
      when map_size(result) == 2 do
    valid_identity?(binding, pilot_id, encounter_id, voyage) and valid_outcome?(kind, outcome)
  end

  def valid_event?(_, _, _, _, _, _), do: false

  def valid_result?(binding, pilot_id, system, encounter_id, result),
    do: valid_event?(:combat_resolved, binding, pilot_id, system, encounter_id, result)

  def valid_identity?(%{script: name} = binding, pilot_id, encounter_id, voyage)
      when is_integer(pilot_id) and pilot_id > 0 and is_integer(voyage) and voyage > 0 do
    with true <- valid_binding?(binding),
         {:ok, script} <- script(name) do
      encounter_id == StoryTraffic.intercept_id(pilot_id, script, voyage)
    else
      _ -> false
    end
  end

  def valid_identity?(_, _, _, _), do: false

  defp valid_outcome?(:combat_armed, :armed), do: true
  defp valid_outcome?(:combat_resolved, outcome), do: outcome in [:victory, :surrender]
  defp valid_outcome?(:combat_failed, outcome),
    do: outcome in [:retreat, :defeat, :escaped, :ignored, :cancelled, :encounter_lost]
  defp valid_outcome?(_, _), do: false
end
