defmodule SpaceNova.Quest.Definition do
  @moduledoc "Structural validation of literal NPC content, not gameplay authorization."

  def validate(
        %{npc: npc, station: station, name: name, revision: revision, topics: topics} = definition
      )
      when map_size(definition) == 5 and is_integer(revision) and revision > 0 and is_list(topics) do
    cond do
      not Enum.all?([npc, station, name], &text?/1) -> {:error, :invalid_identity}
      not Enum.all?(topics, &topic?/1) -> {:error, :invalid_topic}
      not unique_topics?(topics) -> {:error, :duplicate_topic}
      true -> :ok
    end
  end

  def validate(_), do: {:error, :invalid_definition}

  defp topic?(%{id: id, label: label, response: response} = topic)
       when map_size(topic) == 3 do
    Enum.all?([id, label, response], &text?/1)
  end

  defp topic?(_), do: false

  defp text?(value) when is_binary(value), do: String.valid?(value) and String.trim(value) != ""
  defp text?(_), do: false

  defp unique_topics?(topics) do
    ids = Enum.map(topics, & &1.id)
    length(ids) == MapSet.size(MapSet.new(ids))
  end
end
