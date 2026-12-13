defmodule SpaceNova.Quest.Registry do
  @moduledoc "Immutable NPC definition snapshot, indexed by station and contact."

  alias SpaceNova.Quest.Definition

  def new(definitions) when is_list(definitions) do
    Enum.reduce_while(definitions, {:ok, %{}}, fn definition, {:ok, registry} ->
      case Definition.validate(definition) do
        :ok ->
          key = {definition.station, definition.npc}

          if Map.has_key?(registry, key) do
            {:halt, {:error, {:duplicate_npc, key}}}
          else
            {:cont, {:ok, Map.put(registry, key, definition)}}
          end

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  def fetch(registry, station, npc), do: Map.fetch(registry, {station, npc})

  def topic(registry, station, npc, topic_id) do
    with {:ok, definition} <- fetch(registry, station, npc),
         %{} = topic <- Enum.find(definition.topics, &(&1.id == topic_id)) do
      {:ok, topic}
    else
      _ -> :error
    end
  end
end
