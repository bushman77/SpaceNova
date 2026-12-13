defmodule SpaceNova.Quest.Event do
  @moduledoc """
  Internal envelope for already verified station and combat interactions.

  This struct is not proof of authorization. Only trusted server adapters may
  construct events for execution, after validating the action, offer/confirmation
  context, berth, room and proximity. Never decode client payloads into it.
  """

  @enforce_keys [:id, :kind, :pilot_id, :mission_id, :revision, :system_id, :contact]
  defstruct @enforce_keys ++ [combat: nil]

  @kinds [:offer, :accept, :decline, :dialogue, :fee_preview, :fee_confirmed, :turn_in]

  def valid?(%__MODULE__{
        id: id,
        kind: kind,
        pilot_id: pilot_id,
        mission_id: mission_id,
        revision: revision,
        system_id: system_id,
        contact: %{station: station, npc: npc, topic: topic} = contact,
        combat: nil
      }) do
    kind in @kinds and is_integer(pilot_id) and pilot_id > 0 and
      is_integer(revision) and revision > 0 and map_size(contact) == 3 and
      Enum.all?([id, mission_id, system_id, station, npc, topic], &text?/1) and
      String.starts_with?(station, system_id <> ":")
  end

  def valid?(%__MODULE__{
        id: id,
        kind: kind,
        pilot_id: pilot_id,
        mission_id: mission_id,
        revision: revision,
        system_id: system_id,
        contact: binding,
        combat: result
      }) do
    text?(mission_id) and is_integer(revision) and revision > 0 and
      SpaceNova.Quest.CombatObjective.valid_event?(kind, binding, pilot_id, system_id, id, result)
  end

  def valid?(_), do: false

  defp text?(value) when is_binary(value), do: String.valid?(value) and String.trim(value) != ""
  defp text?(_), do: false
end
