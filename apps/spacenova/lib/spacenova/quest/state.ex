defmodule SpaceNova.Quest.State do
  @moduledoc """
  Pure personal, once-only mission state. The persistence adapter must restore
  this state and its receipts under lock; it must not recreate an active or
  completed mission from scratch.
  """

  alias SpaceNova.Quest.Event

  @enforce_keys [:mission_id, :revision, :owner, :scope]
  defstruct @enforce_keys ++
              [
                status: :available,
                completed: MapSet.new(),
                evidence: MapSet.new(),
                funding: %{},
                attempts: %{},
                processed: MapSet.new()
              ]

  def new(%{chapter: chapter} = mission, pilot_id) when is_binary(chapter) do
    case String.split(chapter, ".", parts: 2) do
      [system, _chapter] -> new(mission, pilot_id, {:system, system})
      _ -> {:error, :invalid_scope}
    end
  end

  def new(_, _), do: {:error, :invalid_instance}

  def new(%{id: id, revision: revision}, pilot_id, scope)
      when is_binary(id) and id != "" and is_integer(revision) and revision > 0 and
             is_integer(pilot_id) and pilot_id > 0 do
    if valid_scope?(scope) do
      {:ok,
       %__MODULE__{mission_id: id, revision: revision, owner: {:player, pilot_id}, scope: scope}}
    else
      {:error, :invalid_scope}
    end
  end

  def new(_, _, _), do: {:error, :invalid_instance}

  # Once-only identity deliberately excludes revision. A new definition
  # revision must not create a second rewardable instance for the same pilot.
  def key(%__MODULE__{owner: {:player, pilot_id}, mission_id: mission_id}),
    do: {pilot_id, mission_id}

  def matches?(%__MODULE__{} = state, %Event{} = event) do
    Event.valid?(event) and state.owner == {:player, event.pilot_id} and
      state.mission_id == event.mission_id and state.revision == event.revision and
      in_scope?(state.scope, event)
  end

  def matches?(_, _), do: false

  defp valid_scope?(:global), do: true

  defp valid_scope?({kind, id}) when kind in [:station, :system] and is_binary(id),
    do: String.valid?(id) and String.trim(id) != ""

  defp valid_scope?(_), do: false

  defp in_scope?(:global, _event), do: true
  defp in_scope?({:system, id}, event), do: event.system_id == id
  defp in_scope?({:station, id}, %{contact: %{station: station}}), do: station == id
  defp in_scope?(_, _event), do: false
end
