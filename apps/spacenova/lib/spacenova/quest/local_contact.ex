defmodule SpaceNova.Quest.LocalContact do
  @moduledoc """
  Server-owned directory and projection for scripted ship communications.
  A projected contact is not authorization: World must verify the pilot's
  actual navigation, region, ship condition and channel-owned voyage token
  before the quest adapter may execute a topic.
  """

  alias SpaceNova.Quest.{Dialogue, State}

  @directory %{
    {"sol:remote:venus", "venus_auditor"} => %{
      name: "Nadia Pell",
      location_id: "venus",
      location_name: "Venus",
      role: "Venus orbital freight exchange · Audit clerk",
      message: "Freight exchange audit desk. What record do you need?"
    }
  }

  def lookup(station, npc), do: Map.fetch(@directory, {station, npc})

  def known?(station, npc, name) do
    match?({:ok, %{name: ^name}}, lookup(station, npc))
  end

  @doc "Project the first outstanding, dependency-ready remote dialogue objective."
  def next_objective(mission, %State{status: :active} = state) do
    Enum.find_value(mission.objectives, fn
      %{event: "dialogue", contact: contact} = objective ->
        with false <- MapSet.member?(state.completed, objective.id),
             true <- Enum.all?(objective.requires, &MapSet.member?(state.completed, &1)),
             {:ok, entry} <- lookup(contact.station, contact.npc) do
          {objective, entry}
        else
          _ -> nil
        end

      _ ->
        nil
    end)
  end

  def next_objective(_, _), do: nil

  @doc "Read-only projection using the same dialogue eligibility checks as station contacts."
  def offer(mission, state, registry, facts) do
    with {objective, entry} <- next_objective(mission, state),
         contact <- objective.contact,
         reply <- reply(contact, entry),
         %{kind: :dialogue, label: label} <-
           Enum.find(Dialogue.options(mission, state, registry, reply, facts),
             &(&1.id == contact.topic)
           ) do
      %{
        mission_id: mission.id,
        station_id: contact.station,
        npc_id: contact.npc,
        location_id: entry.location_id,
        name: entry.name,
        role: entry.role,
        title: mission.title,
        message: entry.message,
        topic: contact.topic,
        action_label: label
      }
    else
      _ -> nil
    end
  end

  @doc false
  def reply(%{station: station, npc: npc}, entry) do
    %{
      station_id: station,
      attendant_id: npc,
      name: entry.name,
      role: entry.role,
      message: entry.message,
      topics: []
    }
  end
end
