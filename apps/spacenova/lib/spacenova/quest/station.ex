defmodule SpaceNova.Quest.Station do
  @moduledoc """
  Internal adapter for authenticated station conversations. A fresh Core
  greeting proves the interaction at the time of observation. No database
  work runs inside the map process. The channel owns and consumes context;
  no client-provided context, event identity, station or credits are accepted.
  """

  require Logger

  alias Core.World, as: Simulation
  alias Core.World.SessionManager

  alias SpaceNova.Quest.{
    Campaign,
    Catalog,
    Dialogue,
    Engine,
    Event,
    LocalContact,
    Persistence,
    Presentation,
    State
  }

  @context_seconds 300
  @mutation_kinds [:accept, :dialogue, :fee_confirmed, :turn_in]

  def enabled?, do: is_map(active_catalog())

  defp active_catalog do
    if Application.get_env(:spacenova, :scripted_quests_enabled, false) == true,
      do: Catalog.snapshot()
  end

  @doc "Content-driven dispatch hint only; actual contact and eligibility are checked again."
  def scripted_topic?(topic) when is_binary(topic) do
    case active_catalog() do
      %{topics: topics} -> Map.has_key?(topics, topic)
      _ -> false
    end
  end

  @doc "Append eligible choices to an already validated ordinary conversation."
  def attach_topics(%{topics: topics} = reply, pilot_id, topic \\ nil) do
    if catalog = active_catalog() do
      entries = entries(catalog, pilot_id, nil, &mission_contact?(&1, reply))

      options =
        Enum.flat_map(entries, fn {mission, state, facts} ->
          Dialogue.options(mission, state, catalog.registry, reply, facts)
        end)

      reply = %{reply | topics: topics ++ public_options(options)}

      greeting =
        entries
        |> Enum.filter(fn {mission, _, _} ->
          reply.attendant_id == mission.offer.npc and reply.station_id == mission.offer.station
        end)
        |> preferred(catalog)

      case {topic, greeting} do
        {topic, {mission, state, _facts}} when topic in ["greeting", "contracts"] ->
          %{reply | message: Presentation.greeting(mission, state)}

        _ ->
          reply
      end
    else
      reply
    end
  end

  @doc "Read-only HUD projection; absent/ineligible scripted assignments leave the legacy HUD intact."
  def story_snapshot(pilot_id) do
    if catalog = active_catalog(), do: project_story(catalog, pilot_id, nil)
  end

  @doc "Read-only local communications projection for an outstanding scripted objective."
  def local_contact(pilot_id) do
    if catalog = active_catalog() do
      catalog
      |> entries(pilot_id, nil, fn _ -> true end)
      |> Enum.find_value(fn {mission, state, facts} ->
        LocalContact.offer(mission, state, catalog.registry, facts)
      end)
    end
  end

  @doc false
  # Internal only: World has just revalidated the channel-owned voyage token,
  # authenticated session, navigation and ship condition. Never call from a
  # client payload or from ordinary station dialogue.
  def local_talk(session_id, pilot_id, %{mission_id: id, topic: topic} = contact) do
    with catalog when is_map(catalog) <- active_catalog(),
         ^contact <- local_contact(pilot_id),
         %{id: ^id} <- Map.get(catalog.topics, topic),
         {:ok, entry} <- LocalContact.lookup(contact.station_id, contact.npc_id),
         reply <- LocalContact.reply(%{station: contact.station_id, npc: contact.npc_id}, entry),
         {:ok, response, nil} <- handle(catalog, session_id, pilot_id, reply, topic, nil) do
      {:ok, Map.take(response, [:message, :story])}
    else
      _ -> {:error, :local_story_contact_required}
    end
  end

  # Prefer an active assignment, then an eligible offer, then a completed
  # assignment. Within completed assignments prefer the latest dependency
  # depth, with stable ID as the deterministic tie-break.
  defp preferred(entries, catalog) do
    Enum.min_by(
      entries,
      fn {mission, state, _facts} ->
        priority =
          case state.status do
            :active -> 0
            :available -> 1
            :completed -> 2
          end

        depth =
          if state.status == :completed,
            do: Campaign.sequence_depth(mission, catalog.missions),
            else: 0

        {priority, -depth, mission.id}
      end,
      fn -> nil end
    )
  end

  defp entries(catalog, pilot_id, override, filter) do
    catalog.missions
    |> Enum.filter(filter)
    |> Enum.flat_map(fn mission ->
      loaded =
        case override do
          {id, state, facts} when id == mission.id ->
            {:ok, state, facts}

          _ ->
            case Persistence.load(mission, pilot_id) do
              {:ok, state} -> {:ok, state, facts(catalog, mission, pilot_id, state)}
              error -> error
            end
        end

      case loaded do
        {:ok, state, facts} ->
          if visible?(mission, state, facts) do
            [{mission, state, facts}]
          else
            debug_decline(:unmet_prerequisite, pilot_id, mission.id, :projection)
            []
          end

        {:error, reason} ->
          warn_load(reason, pilot_id, mission.id, :projection)
          []
      end
    end)
  end

  defp project_story(catalog, pilot_id, override) do
    case preferred(entries(catalog, pilot_id, override, fn _ -> true end), catalog) do
      nil ->
        nil

      {mission, state, _facts} ->
        receipt = if state.status == :completed, do: Persistence.reward_receipt(mission, pilot_id)

        if state.status != :completed or receipt do
          Presentation.story(mission, state, catalog.registry, receipt)
        else
          warn_load(:inconsistent_reward_receipt, pilot_id, mission.id, :story_snapshot)
          nil
        end
    end
  end

  defp warn_load(reason, pilot_id, mission_id, event_kind) do
    Logger.warning("Quest projection unavailable: #{reason}",
      quest_reason: reason,
      pilot_id: pilot_id,
      mission_id: mission_id,
      event_kind: event_kind
    )
  end

  defp debug_decline(reason, pilot_id, mission_id, event_kind) do
    if enabled?() do
      Logger.debug("Quest interaction declined: #{reason}",
        quest_reason: reason,
        pilot_id: pilot_id,
        mission_id: mission_id,
        event_kind: event_kind
      )
    end
  end

  defp visible?(mission, %State{status: :available}, facts),
    do: Engine.eligible?(mission.prerequisite, Map.get(facts, :prerequisite))

  defp visible?(_mission, %State{status: status}, _facts), do: status in [:active, :completed]

  @doc "Only invoked by the authenticated world channel with its own previous context."
  def talk(session_id, pilot_id, npc, topic, previous) do
    if catalog = active_catalog() do
      with {:ok, %{player_id: ^pilot_id}} <- SessionManager.fetch(SessionManager, session_id),
           {:ok, reply} <- Simulation.station_talk(session_id, npc, "greeting") do
        handle(catalog, session_id, pilot_id, reply, topic, previous)
      else
        :error -> {:error, :session_not_found}
        {:ok, _} -> {:error, :session_mismatch}
        {:error, _} = error -> error
      end
    else
      {:error, :invalid_station_topic}
    end
  end

  @doc false
  # Internal seam for tests using the real Core roster. Never expose as a
  # client endpoint: the reply and identities must have been verified.
  def handle(catalog, session_id, pilot_id, reply, topic, previous) do
    case Map.fetch(catalog.topics, topic) do
      {:ok, mission} ->
        handle_mission(catalog, mission, session_id, pilot_id, reply, topic, previous)

      :error ->
        {:error, :invalid_station_topic}
    end
  end

  defp handle_mission(catalog, mission, session_id, pilot_id, reply, topic, previous) do
    with {:ok, state} <- Persistence.load(mission, pilot_id),
         facts <- facts(catalog, mission, pilot_id, state),
         {:ok, option} <-
           resolve(catalog, mission, state, reply, facts, previous, session_id, pilot_id, topic),
         {:ok, next, effects} <- execute(catalog, mission, pilot_id, reply, state, option) do
      context = context_for(option, session_id, pilot_id, mission, reply)
      next_previous = previous_contact(context, session_id, pilot_id, mission, reply)

      options =
        Dialogue.options(mission, next, catalog.registry, reply, facts, next_previous)

      # An offer/preview shows only its explicit confirmation. A player can
      # decline by closing the conversation or returning to the greeting.
      topics =
        if context do
          public_options(options)
        else
          reply.topics ++ public_options(options)
        end

      response =
        reply
        |> Map.put(:topics, topics)
        |> Map.put(:message, message(option.response, effects))
        |> Map.put(:quest, snapshot(mission, next))
        |> Map.put(:story, project_story(catalog, pilot_id, {mission.id, next, facts}))

      {:ok, response, context}
    end
  end

  defp resolve(catalog, mission, state, reply, facts, previous, session_id, pilot_id, topic) do
    binding = context_binding(previous, session_id, pilot_id, mission, reply)
    now = System.monotonic_time(:second)
    current = live_contact(binding, now)

    case Dialogue.resolve(mission, state, catalog.registry, reply, facts, current, topic) do
      {:error, :invalid_station_topic} = error ->
        # Diagnose a confirmation failure only when the exact contact/action
        # would otherwise be eligible. Never authorize using an expired token.
        expected =
          cond do
            topic == mission.accept.topic ->
              {:offer, mission.offer}

            true ->
              Enum.find_value(mission.objectives, fn
                %{event: "fee_confirmed", contact: %{topic: ^topic}, fee: %{preview: preview}} ->
                  {:fee_preview, preview}

                _ ->
                  nil
              end)
          end

        if expected && current != expected &&
             match?(
               {:ok, _},
               Dialogue.resolve(mission, state, catalog.registry, reply, facts, expected, topic)
             ) do
          {kind, _} = expected

          expired? =
            case binding do
              {^expected, expires_at} -> expires_at <= now
              _ -> false
            end

          reason =
            case {kind, expired?} do
              {:offer, true} -> :quest_offer_expired
              {:offer, false} -> :quest_offer_required
              {:fee_preview, true} -> :quest_fee_preview_expired
              {:fee_preview, false} -> :quest_fee_preview_required
            end

          debug_decline(reason, pilot_id, mission.id, kind)
          {:error, reason}
        else
          error
        end

      result ->
        result
    end
  end

  defp execute(catalog, mission, pilot_id, reply, _state, %{kind: kind, id: topic})
       when kind in @mutation_kinds do
    [system | _] = String.split(reply.station_id, ":", parts: 2)

    event = %Event{
      id: Ecto.UUID.generate(),
      kind: kind,
      pilot_id: pilot_id,
      mission_id: mission.id,
      revision: mission.revision,
      system_id: system,
      contact: contact(reply, topic)
    }

    case Persistence.record(catalog.index, event) do
      {:ok, next, effects} -> {:ok, next, effects}
      :ignored -> {:error, :invalid_station_topic}
      {:error, _} = error -> error
    end
  end

  defp execute(_catalog, _mission, _pilot_id, _reply, state, _option), do: {:ok, state, []}

  defp facts(catalog, mission, pilot_id, %State{status: :available}),
    do: %{
      pilot_id: pilot_id,
      prerequisite: Persistence.prerequisite(mission, pilot_id, catalog.index)
    }

  defp facts(_catalog, _mission, pilot_id, _state), do: %{pilot_id: pilot_id}

  defp context_for(%{kind: kind, id: topic}, session_id, pilot_id, mission, reply)
       when kind in [:offer, :fee_preview] do
    %{
      session_id: session_id,
      pilot_id: pilot_id,
      mission_id: mission.id,
      revision: mission.revision,
      kind: kind,
      contact: contact(reply, topic),
      expires_at: System.monotonic_time(:second) + @context_seconds
    }
  end

  defp context_for(_, _, _, _, _), do: nil

  defp previous_contact(previous, session_id, pilot_id, mission, reply) do
    previous
    |> context_binding(session_id, pilot_id, mission, reply)
    |> live_contact(System.monotonic_time(:second))
  end

  defp live_contact({contact, expires_at}, now) when expires_at > now, do: contact
  defp live_contact(_, _), do: nil

  defp context_binding(
         %{
           session_id: session_id,
           pilot_id: pilot_id,
           mission_id: id,
           revision: revision,
           kind: kind,
           contact: %{station: station, npc: npc} = contact,
           expires_at: expires_at
         },
         session_id,
         pilot_id,
         %{id: id, revision: revision},
         %{station_id: station, attendant_id: npc}
       )
       when kind in [:offer, :fee_preview] and is_integer(expires_at) do
    {{kind, contact}, expires_at}
  end

  defp context_binding(_, _, _, _, _), do: nil

  defp contact(reply, topic),
    do: %{station: reply.station_id, npc: reply.attendant_id, topic: topic}

  defp mission_contact?(mission, %{station_id: station, attendant_id: npc}) do
    contacts =
      [mission.offer, mission.accept, mission.turn_in] ++
        Enum.flat_map(mission.objectives, fn
          %{contact: contact} -> [contact]
          _ -> []
        end)

    Enum.any?(contacts, &(&1.station == station and &1.npc == npc))
  end

  defp mission_contact?(_, _), do: false

  defp public_options(options), do: Enum.map(options, &Map.take(&1, [:id, :label]))

  defp snapshot(mission, state) do
    %{
      id: mission.id,
      title: mission.title,
      status: state.status,
      completed: Enum.sort(state.completed),
      objectives: Enum.map(mission.objectives, & &1.id)
    }
  end

  defp message(text, effects) do
    Enum.reduce(effects, String.trim(text), fn
      %{kind: :fee, mode: :debit, credits: credits}, acc ->
        acc <> "\n\nAccess fee paid: #{credits} credits."

      %{kind: :fee, mode: :advance, credits: credits}, acc ->
        acc <> "\n\nHelios advanced #{credits} credits; this will be deducted from your reward."

      %{kind: :reward, gross_credits: gross, advance_offset: offset, credited_credits: credited},
      acc ->
        acc <>
          "\n\nAssignment complete. Gross reward: #{gross}; advance offset: #{offset}; credited: #{credited}."

      _, acc ->
        acc
    end)
  end
end
