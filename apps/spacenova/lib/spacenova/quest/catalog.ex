defmodule SpaceNova.Quest.Catalog do
  @moduledoc "Supervised immutable content snapshot discovered from authored campaign files."
  use GenServer
  require Logger

  alias Core.World.StationAttendants
  alias SpaceNova.Quest.{Loader, LocalContact, Router}

  @snapshot_key {__MODULE__, :snapshot}

  def start_link(_opts) do
    root = Application.app_dir(:spacenova, "priv/quests")
    enabled = Application.get_env(:spacenova, :scripted_quests_enabled, false) == true
    GenServer.start_link(__MODULE__, {root, enabled, @snapshot_key}, name: __MODULE__)
  end

  def snapshot do
    case :persistent_term.get(@snapshot_key, nil) do
      {owner, snapshot} ->
        if Process.whereis(__MODULE__) == owner, do: snapshot

      nil ->
        nil
    end
  end

  @doc "Load and validate a candidate without publishing it."
  def build(root) do
    with {:ok, registry} <- Loader.load(root),
         :ok <- validate_roster(registry),
         {:ok, missions} <- read_missions(root, registry),
         {:ok, index} <- Router.new(missions, registry),
         {:ok, topics} <- index_topics(missions) do
      {:ok, %{registry: registry, missions: missions, index: index, topics: topics}}
    end
  end

  defp read_missions(root, registry) do
    paths = root |> Path.join("campaign/**/*.exs") |> Path.wildcard() |> Enum.sort()

    if paths == [] do
      {:error, :no_missions}
    else
      Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, missions} ->
        case Loader.read_campaign(path, registry) do
          {:ok, mission} -> {:cont, {:ok, [mission | missions]}}
          {:error, _} = error -> {:halt, error}
        end
      end)
      |> case do
        {:ok, missions} -> {:ok, Enum.sort_by(missions, & &1.id)}
        error -> error
      end
    end
  end

  # A catalog has one current revision per mission. Distinct missions cannot
  # reuse a topic ID: channel dispatch selects a candidate, then Core and
  # Dialogue independently authorize the exact station, NPC and topic.
  defp index_topics(missions) do
    ids = Enum.map(missions, & &1.id)

    if length(ids) != MapSet.size(MapSet.new(ids)) do
      {:error, :duplicate_mission_id}
    else
      Enum.reduce_while(missions, {:ok, %{}}, fn mission, {:ok, topics} ->
        contacts =
          [mission.offer, mission.accept, mission.turn_in] ++
            Enum.flat_map(mission.objectives, fn
              %{contact: contact, fee: %{preview: preview}} -> [contact, preview]
              %{contact: contact} -> [contact]
              %{event: "combat_resolved"} -> []
            end)

        keys = Enum.map(contacts, & &1.topic) |> Enum.uniq()

        cond do
          Enum.any?(keys, &(not scripted_namespace?(&1, mission))) ->
            {:halt, {:error, {:invalid_topic_namespace, mission.id}}}

          duplicate = Enum.find(keys, &Map.has_key?(topics, &1)) ->
            {:halt, {:error, {:duplicate_mission_topic, duplicate}}}

          true ->
            {:cont, {:ok, Enum.reduce(keys, topics, &Map.put(&2, &1, mission))}}
        end
      end)
    end
  end

  # Existing chapter topics remain wire compatible. New content may use
  # quest.*; ordinary station and legacy story actions cannot be shadowed.
  defp scripted_namespace?(topic, mission) do
    String.starts_with?(topic, "quest.") or
      (mission.chapter == "sol.following_money" and String.starts_with?(topic, "following_money."))
  end

  @impl true
  def init({root, enabled, key}) do
    :persistent_term.erase(key)

    case build(root) do
      {:ok, snapshot} ->
        :persistent_term.put(key, {self(), snapshot})
        {:ok, key}

      {:error, reason} ->
        Logger.error(
          "Quest catalog validation failed: #{inspect(reason, limit: 10, printable_limit: 160)}",
          quest_reason: :invalid_quest_catalog
        )

        if enabled, do: {:stop, {:invalid_quest_catalog, reason}}, else: {:ok, key}
    end
  end

  @impl true
  def terminate(_reason, key) do
    :persistent_term.erase(key)
    :ok
  end

  defp validate_roster(registry) do
    Enum.reduce_while(registry, :ok, fn {{station, npc}, definition}, :ok ->
      if LocalContact.known?(station, npc, definition.name) or
           Enum.any?(
             StationAttendants.public(station),
             &(&1.id == npc and &1.name == definition.name)
           ) do
        {:cont, :ok}
      else
        {:halt, {:error, {:unknown_roster_contact, station, npc}}}
      end
    end)
  end
end
