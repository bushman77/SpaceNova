defmodule SpaceNova.World do
  @moduledoc """
  Persistence-aware entry point to the authoritative world simulation.

  Connecting snapshots the active ship's derived combat and movement stats
  into the runtime entity. Subsequent simulation remains independent of
  PostgreSQL and Phoenix.
  """

  alias Core.World, as: Simulation
  alias Core.World.MapServer
  alias Core.Universe.Navigation, as: SolarNavigation
  alias Core.Universe.OrbitalEntry
  alias Core.Universe.FreeFlightRegion
  alias Core.Universe.StoryTraffic
  alias Core.World.SessionManager
  alias Core.World.MapDefinition
  alias SpaceNova.Accounts
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.Fleet
  alias SpaceNova.Inventory.View, as: InventoryView
  alias SpaceNova.Loadouts
  alias SpaceNova.ShipStats
  alias SpaceNova.ShipCondition
  alias SpaceNova.Piracy
  alias SpaceNova.PilotLocation
  alias SpaceNova.Story
  alias SpaceNova.Quest.Combat, as: QuestCombat
  alias SpaceNova.Story.{Prologue, LeakedRoutes}
  alias SpaceNova.World.PubSub

  @legacy_test_earth_sector Application.compile_env(:spacenova, :legacy_test_earth_sector, false)

  @doc "Resolve an authenticated pilot's current planetary map and arrival pose."
  @spec region_for_player(pos_integer()) :: {:ok, map()} | {:error, term()}
  def region_for_player(user_id) when is_integer(user_id) and user_id > 0 do
    server = Module.concat(SessionManager, SolarNavigation)

    with {:ok, navigation} <- SolarNavigation.snapshot(server, user_id) do
      # Only the test environment runs the isolated legacy Sector 1-1
      # channel fixtures. In production EVERY planet (including Earth)
      # receives the same physical orbital region and collision mechanics.
      if navigation.status == :traveling or is_nil(navigation.location_id) do
        with :ok <- FreeFlightRegion.ensure_started(user_id) do
          FreeFlightRegion.entry(user_id, navigation)
        end
      else
        if @legacy_test_earth_sector and navigation.location_id == "earth" and
             navigation.arrival_origin_id == nil do
          {:ok,
           %{
             map_id: "1-1",
             position: MapDefinition.starting_map().spawn,
             attitude: %{yaw: 0.0, pitch: 0.0, roll: 0.0}
           }}
        else
          OrbitalEntry.entry(
            navigation.arrival_origin_id,
            navigation.location_id,
            user_id,
            navigation.voyage_number
          )
        end
      end
    end
  end

  @doc "Persisted choice of active configuration, defaulting to one for old pilots."
  def active_configuration(user_id) when is_integer(user_id) do
    case Accounts.get_player_account!(user_id) do
      %PlayerAccount{data: %{"active_configuration" => 2}} -> 2
      _ -> 1
    end
  end

  @spec connect(pos_integer(), 1 | 2, keyword()) ::
          {:ok, Core.World.Session.t()} | {:error, term()}
  def connect(user_id, config_no \\ 1, opts \\ []) do
    with :ok <- recover_prepared_departure(user_id),
         {:ok, player_ship} <- Fleet.get_active_ship(user_id),
         {:ok, stats} <- ShipStats.calculate(user_id, player_ship.id, config_no),
         {:ok, condition} <-
           ShipCondition.load_or_initialize(user_id, player_ship.id, stats),
         {:ok, entry} <- region_for_player(user_id),
         {:ok, navigation} <-
           SolarNavigation.snapshot(
             Module.concat(SessionManager, SolarNavigation),
             user_id
           ) do
      # While automated cruise is active, the saved strategic position is
      # authoritative; a previous manual cockpit pose must not override it.
      entry =
        if navigation.status == :traveling and not navigation.free_flight do
          entry
        else
          PilotLocation.restore_entry(
            user_id,
            player_ship.id,
            entry,
            navigation.voyage_number
          )
        end

      requested_map = Keyword.get(opts, :map_id, entry.map_id)

      if requested_map == entry.map_id do
        case Simulation.connect(user_id, stats,
               map_id: requested_map,
               entry: entry,
               ship_instance_id: player_ship.id,
               combat_condition: condition
             ) do
          {:ok, _session} = success ->
            # Refresh the policy cache from durable faction standings on every
            # authenticated reconnection. No DB queries run in the map tick.
            server = Module.concat(SessionManager, SolarNavigation)

            Enum.each(Piracy.reputations(user_id), fn {faction, standing} ->
              :ok =
                SolarNavigation.set_faction_standing(
                  server,
                  user_id,
                  faction,
                  standing
                )
            end)

            session_id = elem(success, 1).id

            with :ok <- maybe_restore_docked(session_id, entry),
                 :ok <- maybe_restore_station_position(session_id, entry),
                 :ok <- SolarNavigation.resume_after_login(server, user_id) do
              success
            else
              {:error, reason} ->
                _ = Simulation.disconnect(session_id)
                {:error, {:location_resume_failed, reason}}
            end

          error ->
            error
        end
      else
        {:error, :wrong_orbital_region}
      end
    end
  end

  # Reconnect to the station the durable record names, not to whichever one
  # the map happens to own. A record with no identifier predates station
  # identity and can only be Green Starbase.
  defp maybe_restore_docked(session_id, %{docked: true} = entry),
    do:
      Simulation.restore_dock(session_id,
        station_id: Map.get(entry, :station_id)
      )

  defp maybe_restore_docked(_session_id, _entry), do: :ok

  defp maybe_restore_station_position(
         session_id,
         %{docked: true, station_position: position}
       ),
       do: Simulation.restore_station_position(session_id, position)

  defp maybe_restore_station_position(_session_id, _entry), do: :ok

  @doc """
  Request a berth at the station this pilot's map owns; save the confirmed
  berth before acknowledging it.
  """
  def dock(session_id) do
    case Simulation.dock(session_id) do
      {:ok, status} ->
        case checkpoint_location(session_id) do
          :ok ->
            {:ok, status}

          {:error, reason} ->
            _ = Simulation.launch(session_id)
            {:error, {:docking_checkpoint_failed, reason}}
        end

      error ->
        error
    end
  end

  @doc "Launch an authenticated parked ship without rebuilding its combat state."
  def launch(session_id) do
    case Simulation.launch(session_id) do
      {:ok, _status} = result ->
        case checkpoint_location(session_id) do
          :ok ->
            :ok

          {:error, reason} ->
            require Logger
            Logger.warning("Green Starbase launch checkpoint: #{inspect(reason)}")
        end

        result

      error ->
        error
    end
  end

  defdelegate docking_status(session_id), to: Simulation

  @doc "Private live or parked combat condition for the authenticated world session."
  def ship_condition(session_id) do
    with {:ok, %{combat: combat}} <- Simulation.ship_condition(session_id) do
      {:ok, Map.take(combat, [:hull, :max_hull, :shields, :max_shields])}
    end
  end

  @doc """
  Accept bounded station-walking axes for the authenticated docked session.
  The map process owns the avatar coordinates and collision; only the desktop
  pilot's world channel can invoke this API.
  """
  def station_walk(session_id, input) when is_map(input),
    do: Simulation.station_walk(session_id, input)

  @doc "Apply a bounded station heading change, not a client-supplied pose."
  def station_look(session_id, input) when is_map(input),
    do: Simulation.station_look(session_id, input)

  @doc "Repair the authenticated docked ship at Mara's workbench (complimentary)."
  def station_repair(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, dialogue} <- Simulation.station_talk(session_id, "repair", "greeting"),
         {:ok, %{docked: true, ship_instance_id: ship_id, combat: %{status: :alive}}} <-
           Simulation.ship_condition(session_id),
         {:ok, _durable} <- ShipCondition.story_patch(session.player_id, ship_id),
         {:ok, %{combat: repaired}} <- Simulation.station_patch_hull(session_id) do
      reply =
        dialogue
        |> Map.put(
          :message,
          "Repairs complete: hull #{repaired.hull}/#{repaired.max_hull}, " <>
            "shields #{repaired.shields}/#{repaired.max_shields}. No credits charged."
        )
        |> Map.put(
          :repair,
          Map.take(
            repaired,
            [:hull, :max_hull, :shields, :max_shields]
          )
        )
        |> with_story_topics(session.player_id)

      {:ok, reply}
    else
      :error -> {:error, :session_not_found}
      {:ok, %{combat: %{status: :destroyed}}} -> {:error, :ship_not_alive}
      error -> error
    end
  end

  @doc "Tarek Sol's Trade Exchange board: credits, hold usage and prices."
  def trade_snapshot(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, _} <- Simulation.station_talk(session_id, "trade", "greeting"),
         {:ok, %{docked: true}} <- Simulation.ship_condition(session_id) do
      SpaceNova.Trade.snapshot(session.player_id)
    else
      :error -> {:error, :session_not_found}
      {:ok, %{docked: false}} -> {:error, :not_docked}
      error -> error
    end
  end

  @doc """
  Sell or buy cargo at the Trade Exchange. MapServer serializes the trade
  against dock, walk and launch and proves the pilot stands at Tarek's kiosk.
  """
  def trade(session_id, action, cargo_id, amount) when action in [:sell, :buy] do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      Simulation.station_purchase(
        session_id,
        fn _ship_report ->
          apply(SpaceNova.Trade, action, [session.player_id, cargo_id, amount])
        end,
        attendant: "trade"
      )
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Inspect the authenticated pilot's owned fittings at Ilya's station kiosk."
  def outfitting_snapshot(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, _} <- Simulation.station_talk(session_id, "outfitting", "greeting"),
         {:ok, %{docked: true, ship_instance_id: ship_id}} <-
           Simulation.ship_condition(session_id) do
      SpaceNova.Outfitting.snapshot(
        session.player_id,
        ship_id,
        active_configuration(session.player_id)
      )
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Preview an owned ship-slot equipment change without mutating state."
  def outfitting_preview(session_id, config, kind, slot, item_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, _} <- Simulation.station_talk(session_id, "outfitting", "greeting"),
         {:ok, %{docked: true, ship_instance_id: ship_id}} <-
           Simulation.ship_condition(session_id) do
      SpaceNova.Outfitting.preview(session.player_id, ship_id, config, kind, slot, item_id)
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Purchase one listed equipment item, charging the authenticated account."
  def outfitting_purchase(session_id, item_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      active = active_configuration(session.player_id)

      Simulation.station_purchase(session_id, fn %{ship_instance_id: ship_id} ->
        SpaceNova.Outfitting.purchase(session.player_id, ship_id, active, item_id)
      end)
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Apply a fitted item while MapServer serializes dock, walk and launch."
  def outfitting_fit(session_id, config, kind, slot, item_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      active = active_configuration(session.player_id)

      Simulation.station_refit(session_id, fn ship_report ->
        SpaceNova.Outfitting.fit(
          session.player_id,
          ship_report,
          active,
          config,
          kind,
          slot,
          item_id
        )
      end)
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Request a nearby map-owned door to open."
  def station_open_door(session_id, facility_id)
      when is_binary(facility_id) and byte_size(facility_id) in 1..256,
    do: Simulation.station_open_door(session_id, facility_id)

  def station_open_door(_, _), do: {:error, :invalid_door}

  @doc """
  Talk to a nearby station attendant; no client-supplied location.

  Story topics (`"story"`) are validated twice: MapServer checks the room
  and distance through a greeting, then the story engine checks the topic
  is offered at this pilot's step before it records the dialogue.
  """
  def station_talk(session_id, attendant_id, "story")
      when is_binary(attendant_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, reply} <- Simulation.station_talk(session_id, attendant_id, "greeting"),
         {:ok, message} <- Story.talk(session.player_id, attendant_id, session_id: session_id) do
      {:ok, with_story_topics(%{reply | message: message}, session.player_id)}
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  def station_talk(session_id, attendant_id, topic)
      when topic in ["leaked_routes.decline_station_records", "leaked_routes.decline_follow_copy"] do
    station_talk(session_id, attendant_id, "greeting")
  end

  def station_talk(session_id, attendant_id, <<"leaked_routes.", _::binary>> = topic)
      when is_binary(attendant_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, reply} <- Simulation.station_talk(session_id, attendant_id, "greeting"),
         {:ok, message, offer_topics} <-
           Story.leaked_routes_talk(session.player_id, attendant_id, topic) do
      reply = %{reply | message: message}

      {:ok,
       if(is_list(offer_topics),
         do: %{reply | topics: offer_topics},
         else: with_story_topics(reply, session.player_id)
       )}
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  def station_talk(session_id, attendant_id, topic)
      when is_binary(attendant_id) and is_binary(topic) do
    with {:ok, reply} <- Simulation.station_talk(session_id, attendant_id, topic) do
      case SessionManager.fetch(SessionManager, session_id) do
        {:ok, session} ->
          reply =
            if attendant_id == "missions" and topic in ["greeting", "contracts"] do
              case LeakedRoutes.juno_message(Story.progress(session.player_id), topic) do
                nil -> reply
                message -> %{reply | message: message}
              end
            else
              reply
            end

          {:ok, with_story_topics(reply, session.player_id, topic)}

        _ ->
          {:ok, reply}
      end
    end
  end

  # Called only after the authenticated channel verifies the conversation offer.
  def accept_station_story(session_id, attendant_id),
    do: accept_station_story(session_id, attendant_id, :accept_station_records)

  def accept_station_story(session_id, "missions", event)
      when event in [:accept_station_records, :accept_follow_copy] do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, reply} <- Simulation.station_talk(session_id, "missions", "greeting"),
         {:ok, message} <- Story.accept_leaked_routes(session.player_id, event) do
      {:ok, with_story_topics(%{reply | message: message}, session.player_id)}
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  def accept_station_story(_, _, _), do: {:error, :invalid_station_topic}

  defp with_story_topics(%{attendant_id: id, topics: topics} = reply, player_id, topic \\ nil) do
    %{reply | topics: topics ++ Story.topics(player_id, id)}
    |> SpaceNova.Quest.Station.attach_topics(player_id, topic)
  end

  @doc "Open the eligible planetary contact without granting any evidence."
  def local_story_contact(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         %{chapter: "sol.leaked_routes"} = progress <- Story.progress(session.player_id),
         %{} = contact <-
           LeakedRoutes.local_contact(progress) ||
             SpaceNova.Quest.Station.local_contact(session.player_id),
         {:ok, navigation} <- Simulation.solar_snapshot(session_id),
         true <- LeakedRoutes.local_contact_available?(contact, navigation),
         {:ok, %{map_id: map_id}} <- region_for_player(session.player_id),
         true <- map_id == session.map_id,
         {:ok, %{docked: false, combat: %{status: :alive, hull: hull}}} when hull > 0 <-
           Simulation.ship_condition(session_id),
         {:ok, nil} <- Simulation.pending_tactical_cleanup(session_id) do
      {:ok, contact, {session_id, navigation.voyage_number, contact.npc_id, contact.topic}}
    else
      _ -> {:error, :local_story_contact_unavailable}
    end
  end

  @doc "Revalidate the channel-owned contact before recording the selected topic."
  def local_story_talk(session_id, token, topic) do
    with {:ok, %{npc_id: npc_id, topic: ^topic} = contact, ^token} <-
           local_story_contact(session_id),
         {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      if Map.has_key?(contact, :mission_id) do
        SpaceNova.Quest.Station.local_talk(session_id, session.player_id, contact)
      else
        case local_story_topic(session.player_id, npc_id, topic) do
          {:ok, message} -> {:ok, %{message: message, story: Story.snapshot(session.player_id)}}
          _ -> {:error, :local_story_contact_required}
        end
      end
    else
      _ -> {:error, :local_story_contact_required}
    end
  end

  defp local_story_topic(player_id, "venus_auditor", "leaked_routes.accept_secure_record"),
    do: Story.accept_leaked_routes(player_id, :accept_secure_record)

  defp local_story_topic(player_id, npc_id, topic) do
    case Story.leaked_routes_talk(player_id, npc_id, topic) do
      {:ok, message, nil} -> {:ok, message}
      _ -> {:error, :invalid_story_topic}
    end
  end

  @doc "Reconcile and stage personal scripted combat using fresh authenticated navigation."
  def advance_scripted_combat(session_id) do
    with true <- QuestCombat.available?(),
         {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, nil} <- Simulation.pending_tactical_cleanup(session_id),
         {:ok, navigation} <- Simulation.solar_snapshot(session_id) do
      server = Module.concat(SessionManager, SolarNavigation)

      result =
        QuestCombat.advance(
          QuestCombat.active_catalog(),
          session.player_id,
          navigation,
          fn script, voyage ->
            with {:ok, %{docked: false, combat: %{status: :alive, hull: hull}}} when hull > 0 <-
                   Simulation.ship_condition(session_id) do
              GenServer.call(server, {:stage_story_contact, session.player_id, script, voyage})
            else
              _ -> {:error, :ship_unavailable}
            end
          end,
          fn id -> GenServer.call(server, {:story_settlement, session.player_id, id}) end
        )

      publish_combat_progress(session.player_id, result)
      result
    else
      _ -> :ignored
    end
  rescue
    error ->
      require Logger
      Logger.warning("Scripted combat reconciliation failed: " <> Exception.message(error))
      :ignored
  end

  defp publish_combat_progress(player_id, {:ok, state, []}) do
    if Enum.any?(state.attempts, fn {_, attempt} -> attempt.status == :resolved end) do
      if story = SpaceNova.Quest.Station.story_snapshot(player_id) do
        PubSub.broadcast("sol", :scripted_quest_updated, %{player_id: player_id, story: story})
      end
    end
  end

  defp publish_combat_progress(_, _), do: :ok

  @doc "Stage a private interception only on the active, verified Earth-bound voyage."
  def advance_intercept(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         %{chapter: "sol.leaked_routes", step: 8, skipped: false} = progress <-
           Story.progress(session.player_id),
         {:ok, navigation} <- Simulation.solar_snapshot(session_id),
         true <- StoryTraffic.intercept_route?(navigation),
         voyage <- navigation.voyage_number,
         id <- StoryTraffic.intercept_id(session.player_id, voyage),
         {:ok, armed} <- arm_intercept(session.player_id, progress, id, voyage),
         true <-
           armed.flags["intercept_staged"] != true and is_nil(armed.flags["intercept_failed"]),
         {:ok, %{pending_encounter: %{id: ^id}}} <-
           GenServer.call(
             Module.concat(SessionManager, SolarNavigation),
             {:stage_story_contact, session.player_id, :leaked_routes_intercept, voyage}
           ) do
      Story.record(session.player_id, {:leaked_routes, {:intercept_staged, id, voyage}})
    else
      _ -> :ignored
    end
  end

  defp arm_intercept(player_id, progress, id, voyage) do
    if progress.flags["intercept_id"] == id and progress.flags["intercept_voyage"] == voyage do
      {:ok, progress}
    else
      case Story.record(player_id, {:leaked_routes, {:arm_intercept, id, voyage}}) do
        {:ok, %{progress: armed}} -> {:ok, armed}
        _ -> :ignored
      end
    end
  end

  @doc "Reconcile an orphaned interception at the authenticated join boundary."
  def recover_intercept(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         %{
           chapter: "sol.leaked_routes",
           step: 8,
           skipped: false,
           flags: %{"intercept_id" => id, "intercept_voyage" => voyage}
         } <- Story.progress(session.player_id),
         {:ok, nil} <- Simulation.pending_tactical_cleanup(session_id),
         {:ok, navigation} <- Simulation.solar_snapshot(session_id) do
      case navigation do
        %{pending_encounter: %{id: ^id}, voyage_number: ^voyage} ->
          Story.record(session.player_id, {:leaked_routes, {:intercept_staged, id, voyage}})

        %{tactical_encounter: nil, pending_encounter: nil} ->
          server = Module.concat(SessionManager, SolarNavigation)

          outcome =
            case GenServer.call(server, {:story_settlement, session.player_id, id}) do
              %{outcome: result, report: %{encounter_id: ^id, voyage_number: ^voyage}}
              when result in [:surrender, :victory, :retreat, :defeat, :escaped] ->
                result

              _ ->
                :encounter_lost
            end

          finish_intercept(session.player_id, id, voyage, outcome)

        _ ->
          :ignored
      end
    else
      _ -> :ignored
    end
  end

  defp finish_intercept(player_id, id, voyage, outcome) do
    if id == StoryTraffic.intercept_id(player_id, voyage) do
      result =
        Story.record(player_id, {:leaked_routes, {:intercept_finished, id, voyage, outcome}})

      if match?({:ok, _}, result), do: Simulation.solar_clear_story_contacts(player_id)
      result
    else
      :ignored
    end
  end

  @doc """
  Read-only, authenticated pilot hold and equipment inventory. Unlike
  station outfitting, this works during Atlas cruise, cockpit flight and
  docking. Client-provided player IDs and item counts are never accepted.
  """
  def pilot_inventory(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      with {:ok, view} <- InventoryView.snapshot(session.player_id, active_configuration(session.player_id)),
           {:ok, personal} <- SpaceNova.World.SurfaceEquipment.inventory(session.player_id) do
        surface_facts = case Simulation.surface_equipment_preview(session_id, fn facts -> {:ok, facts} end) do
          {:ok, facts} -> facts
          _ -> %{}
        end
        enabled = SpaceNova.World.SurfaceGathering.crafting_available?(surface_facts)
        crafting = %{enabled: enabled, recipes: if(enabled,
          do: Core.Inventory.PersonalCraft.recipes(Core.Inventory.Catalog.all()), else: [])}
        progression =
          case SpaceNova.Progression.snapshot(session.player_id, surface_facts, personal.entries) do
            {:ok, snapshot} -> snapshot
            {:error, _} -> %{available: false}
          end

        {:ok, view |> Map.put(:personal, Map.put(personal, :crafting, crafting))
          |> Map.put(:progression, progression)}
      end
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Read an owned equipment descriptor at the authenticated surface avatar."
  def surface_equipment_asset(session_id, %{"entry_id" => entry_id})
      when is_binary(entry_id) and byte_size(entry_id) <= 64 do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceEquipment.preview_asset(facts.user_id, entry_id, facts)
    end)
  end

  def surface_equipment_asset(_, _), do: {:error, :invalid_placement_request}

  @doc "Read local-playtest resource nodes from the authenticated surface."
  def surface_resources(session_id) do
    if SpaceNova.World.SurfaceGathering.enabled?() do
      Simulation.surface_equipment_preview(session_id, &SpaceNova.World.SurfaceGathering.snapshot/1,
        resource_action: :snapshot)
    else
      disabled = %{enabled: false, nodes: []}
      # Clear a previously issued collider snapshot if the development toggle
      # is switched off; preserve the disabled response outside the surface.
      _ = Simulation.surface_equipment_preview(session_id, fn _ -> {:ok, disabled} end,
        resource_action: :snapshot)
      {:ok, disabled}
    end
  end

  def gather_surface_resource(session_id, %{"node_id" => node_id, "generation" => generation})
      when is_binary(node_id) and byte_size(node_id) in 1..64 and
           is_integer(generation) and generation >= 0 do
    if SpaceNova.World.SurfaceGathering.enabled?() do
      Simulation.surface_equipment_preview(session_id, fn facts ->
        SpaceNova.World.SurfaceGathering.gather(facts, node_id, generation)
      end)
    else
      {:error, :gathering_disabled}
    end
  end

  def gather_surface_resource(_, _), do: {:error, :invalid_resource}

  def cut_surface_resource(session_id, %{"node_id" => node_id, "generation" => generation, "slot" => slot}, progress)
      when is_binary(node_id) and byte_size(node_id) in 1..64 and is_integer(generation) and generation >= 0 and
           slot in ["primary", "secondary"] do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceGathering.cut_tick(facts, node_id, generation, progress,
        System.monotonic_time(:millisecond), slot)
    end, resource_action: :cut)
  end
  def cut_surface_resource(_, _, _), do: {:error, :invalid_resource}

  def recharge_surface_pack(session_id) do
    Simulation.surface_equipment_preview(session_id, &SpaceNova.World.SurfaceGathering.recharge/1)
  end

  def personal_craft(session_id, %{"recipe_id" => id, "request_key" => key})
      when is_binary(id) and byte_size(id) in 1..64 and is_binary(key) and byte_size(key) in 1..64 do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceGathering.craft(facts, id, key)
    end)
  end
  def personal_craft(_, _), do: {:error, :invalid_craft_request}

  def personal_compact(session_id) do
    Simulation.surface_equipment_preview(session_id, &SpaceNova.World.SurfaceGathering.compact/1)
  end

  def personal_slot(session_id, %{"entry_id" => id, "action" => action} = input)
      when is_binary(id) and byte_size(id) <= 64 and action in ["equip", "unequip"] do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceGathering.change_slot(facts, id, action, input["slot"])
    end)
  end
  def personal_slot(_, _), do: {:error, :invalid_slot_request}

  @doc "Run an explicitly selected portable bench experiment at the verified surface position."
  def starter_research(session_id, %{"technology_id" => id, "stage" => stage})
      when is_binary(id) and byte_size(id) in 1..64 and stage in ["start", "analysis", "prototype", "validation"] do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.IndustrialInventory.starter_research(facts, id, stage)
    end)
  end
  def starter_research(_, _), do: {:error, :invalid_research_step}

  def construction_descriptor(session_id, %{"blueprint_id" => id, "slot" => slot})
      when is_binary(id) and byte_size(id) in 1..64 and slot in ["primary", "secondary"] do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceEquipment.construction_project(facts.user_id, id, slot, facts)
    end)
  end
  def construction_descriptor(_, _), do: {:error, :invalid_blueprint}

  def construction_survey(session_id, %{"blueprint_id" => id, "slot" => slot, "x" => x, "z" => z, "yaw" => yaw} = input)
      when is_binary(id) and byte_size(id) in 1..64 and slot in ["primary", "secondary"] and
           is_number(x) and is_number(z) and is_number(yaw) do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceEquipment.construction_project(facts.user_id, id, slot, facts, %{x: x, z: z, yaw: yaw, lift: Map.get(input, "lift", 0), level: Map.get(input, "level", 0)})
    end)
  end
  def construction_survey(_, _), do: {:error, :invalid_blueprint}

  def construction_place(session_id, %{"blueprint_id" => id, "slot" => slot,
        "claim_id" => claim_id, "request_key" => key, "x" => x, "z" => z, "yaw" => yaw} = input)
      when is_binary(id) and byte_size(id) in 1..64 and slot in ["primary", "secondary"] and is_binary(claim_id) and byte_size(claim_id) == 36 and
           is_binary(key) and byte_size(key) in 1..128 and is_number(x) and is_number(z) and is_number(yaw) do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.IndustrialInventory.build_claim_piece(facts.user_id, claim_id, slot, key, id,
        %{x: x, z: z, yaw: yaw, lift: Map.get(input, "lift", 0), level: Map.get(input, "level", 0)}, facts)
    end)
  end
  def construction_place(_, _), do: {:error, :invalid_placement_request}

  @claim_cells Core.World.Territory.cell_range()
  def construction_door(session_id, %{"claim_id" => claim_id, "socket" => socket,
        "i" => i, "j" => j, "open" => open} = input)
      when is_binary(claim_id) and byte_size(claim_id) == 36 and is_boolean(open) and
           socket in ["edge0", "edge1", "edge2", "edge3"] and i in @claim_cells and j in @claim_cells do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.IndustrialInventory.set_claim_door(facts.user_id, claim_id, {i, j}, socket, open, Map.put(facts, :level, Map.get(input, "level", 0)))
    end)
  end
  def construction_door(_, _), do: {:error, :invalid_door}

  def claim_container_open(session_id, %{"claim_id" => claim_id, "i" => i, "j" => j} = input)
      when is_binary(claim_id) and byte_size(claim_id) == 36 and i in @claim_cells and j in @claim_cells do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.ClaimContainer.open(facts.user_id, claim_id, {i, j},
        Map.put(facts, :level, Map.get(input, "level", 0)))
    end)
  end

  def claim_container_open(_, _), do: {:error, :invalid_container}

  def claim_container_transfer(session_id, %{"claim_id" => claim_id, "i" => i, "j" => j,
        "direction" => direction, "entry_id" => entry_id, "quantity" => quantity} = input)
      when is_binary(claim_id) and byte_size(claim_id) == 36 and i in @claim_cells and j in @claim_cells and
           direction in ["deposit", "withdraw"] and is_binary(entry_id) and byte_size(entry_id) == 36 and
           is_integer(quantity) and quantity > 0 do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.ClaimContainer.move(facts.user_id, claim_id, {i, j}, direction, entry_id, quantity,
        Map.put(facts, :level, Map.get(input, "level", 0)))
    end)
  end

  def claim_container_transfer(_, _), do: {:error, :invalid_transfer}

  def construction_demolition_preview(session_id, %{"claim_id" => claim_id, "slot" => slot,
        "kind" => kind, "i" => i, "j" => j} = input)
      when is_binary(claim_id) and byte_size(claim_id) == 36 and slot in ["primary", "secondary"] and
           is_binary(kind) and byte_size(kind) in 1..16 and is_integer(i) and i in @claim_cells and is_integer(j) and j in @claim_cells do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceEquipment.demolition_preview(facts.user_id, claim_id, slot, kind, {i, j}, Map.put(facts, :level, Map.get(input, "level", 0)))
    end)
  end
  def construction_demolition_preview(_, _), do: {:error, :invalid_demolition_target}

  def construction_demolish(session_id, %{"claim_id" => claim_id, "slot" => slot,
        "kind" => kind, "i" => i, "j" => j, "token" => token} = input)
      when is_binary(claim_id) and byte_size(claim_id) == 36 and slot in ["primary", "secondary"] and
           is_binary(kind) and byte_size(kind) in 1..16 and is_integer(i) and i in @claim_cells and is_integer(j) and j in @claim_cells and
           is_binary(token) and byte_size(token) == 64 do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.IndustrialInventory.demolish_claim_piece(facts.user_id, claim_id, slot, kind, {i, j}, token, Map.put(facts, :level, Map.get(input, "level", 0)))
    end)
  end
  def construction_demolish(_, _), do: {:error, :invalid_demolition_target}

  @doc "Read restored public equipment instances from the live surface revision."
  def surface_equipment_snapshot(session_id) do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.TerritorialClaim.snapshot(facts)
    end)
  end

  def place_territorial_claim(session_id, %{"entry_id" => entry_id, "request_key" => request_key,
        "x" => x, "z" => z, "yaw" => yaw})
      when is_binary(entry_id) and byte_size(entry_id) <= 64 and
             is_binary(request_key) and byte_size(request_key) in 1..128 and
             is_number(x) and is_number(z) and is_number(yaw) do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.IndustrialInventory.claim_territory(facts.user_id, entry_id, request_key,
        %{x: x, z: z, yaw: yaw}, facts)
    end)
  end
  def place_territorial_claim(_, _), do: {:error, :invalid_placement_request}

  @doc "Advisory survey from the authenticated live surface position."
  def surface_equipment_preview(session_id, %{
        "entry_id" => entry_id, "x" => x, "z" => z, "yaw" => yaw
      })
      when is_binary(entry_id) and byte_size(entry_id) <= 64 and
             is_number(x) and is_number(z) and is_number(yaw) do
    Simulation.surface_equipment_preview(session_id, fn facts ->
      SpaceNova.World.SurfaceEquipment.preview(
        facts.user_id, entry_id, %{x: x, z: z, yaw: yaw}, facts
      )
    end)
  end

  def surface_equipment_preview(_, _), do: {:error, :invalid_placement_request}

  @doc "Pilot story state for the HUD (join payload and reconnects)."
  def story_snapshot(player_id) do
    SpaceNova.Quest.Station.story_snapshot(player_id) || Story.snapshot(player_id)
  end

  @doc "Read an authenticated pilot's current mission offer from Helios dispatch."
  def dispatcher_offer(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      Prologue.mission_offer(Story.prologue_progress(session.player_id))
    else
      :error -> {:error, :session_not_found}
    end
  end

  @doc "Accept Ross's NPC-issued mission; internal engine still verifies step 2."
  def dispatcher_accept(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, _offer} <- Prologue.mission_offer(Story.prologue_progress(session.player_id)) do
      case Story.record(session.player_id, :accept_consignment, session_id: session_id) do
        {:ok, %{story: story}} -> {:ok, story}
        :ignored -> {:error, :mission_unavailable}
        {:error, _} = error -> error
      end
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Skip/resume are HUD controls. Assignment acceptance belongs to its NPC."
  def story_action(session_id, action) when action in ["skip", "resume"] do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
      event =
        case action do
          "skip" -> :skip
          "resume" -> :resume
        end

      case Story.record(session.player_id, event, session_id: session_id) do
        {:ok, %{story: story}} -> {:ok, story}
        :ignored -> {:error, :story_action_unavailable}
        {:error, _} = error -> error
      end
    else
      :error -> {:error, :session_not_found}
    end
  end

  def story_action(_session_id, _action), do: {:error, :invalid_story_action}

  @doc """
  Recover an orphaned First Run rescue at a session lifecycle boundary only.
  Read the current authoritative navigation and ensure no map settlement
  is awaiting cleanup. Do not infer failure from a queued navigation event.
  """
  def recover_story_encounter(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         %{step: 6, skipped: false} = progress <- Story.progress(session.player_id),
         true <- Story.prologue_active?(progress),
         {:ok, nil} <- Simulation.pending_tactical_cleanup(session_id),
         {:ok, %{tactical_encounter: nil, pending_encounter: nil} = navigation} <-
           Simulation.solar_snapshot(session_id) do
      story_record(session.player_id, {:rescue_recovery, navigation}, session_id)
    else
      _ -> :ignored
    end
  end

  @doc """
  Report a server-confirmed event to the story engine on behalf of the
  authenticated session. Story failures never fail the underlying action.
  """
  def story_event(session_id, event) do
    case SessionManager.fetch(SessionManager, session_id) do
      {:ok, session} -> story_record(session.player_id, event, session_id)
      _ -> :ignored
    end
  end

  defp story_record(player_id, event, session_id) do
    case Story.record(player_id, event, session_id: session_id) do
      {:error, reason} ->
        require Logger
        Logger.warning("story event #{inspect(elem_or(event))} not recorded: #{inspect(reason)}")
        {:error, reason}

      other ->
        other
    end
  rescue
    error ->
      require Logger
      Logger.error("story event failed: " <> Exception.message(error))
      {:error, :story_unavailable}
  end

  defp elem_or(event) when is_tuple(event), do: elem(event, 0)
  defp elem_or(event), do: event

  @doc "Settle any live combat and persist map-owned damage before disconnecting."
  def disconnect(session_id) do
    with :ok <- settle_on_disconnect(session_id),
         {:ok, %{player_id: player_id, ship_instance_id: ship_id, combat: condition} = report} <-
           Simulation.prepare_disconnect(session_id),
         :ok <- ShipCondition.save_verified(player_id, ship_id, condition),
         :ok <- persist_verified_pose(session_id, report),
         :ok <-
           SolarNavigation.pause_for_logout(
             Module.concat(SessionManager, SolarNavigation),
             player_id
           ) do
      Simulation.disconnect(session_id)
    end
  end

  @doc "Periodic server-only pose checkpoint, independent of client input."
  def checkpoint_location(session_id) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, navigation} <-
           SolarNavigation.snapshot(
             Module.concat(SessionManager, SolarNavigation),
             session.player_id
           ) do
      if session.map_id == "sol:earth" do
        Simulation.checkpoint_pose(session_id, fn report ->
          PilotLocation.save_pose(session.player_id, session.map_id, navigation, report)
        end)
      else
        with {:ok, report} <- Simulation.ship_condition(session_id) do
          PilotLocation.save_pose(session.player_id, session.map_id, navigation, report)
        end
      end
    else
      :error -> {:error, :session_not_found}
      error -> error
    end
  end

  @doc "Free, immediate development shuttle; destination is server-owned."
  def surface_transfer(session_id, attendant_id, topic) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         true <- session.map_id == "sol:earth",
         {:ok, %{status: :idle, location_id: "earth", tactical_encounter: nil} = navigation} <-
           SolarNavigation.snapshot(
             Module.concat(SessionManager, SolarNavigation),
             session.player_id
           ) do
      Simulation.surface_transfer(session_id, attendant_id, topic, fn report ->
        PilotLocation.save_passenger_pose(session.player_id, session.map_id, navigation, report)
      end)
    else
      false -> {:error, :surface_route_unavailable}
      :error -> {:error, :session_not_found}
      {:ok, _} -> {:error, :invalid_passenger_navigation}
      error -> error
    end
  end

  defp persist_verified_pose(session_id, report) do
    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, navigation} <-
           SolarNavigation.snapshot(
             Module.concat(SessionManager, SolarNavigation),
             session.player_id
           ) do
      PilotLocation.save_pose(session.player_id, session.map_id, navigation, report)
    else
      :error -> {:error, :session_not_found}
      {:error, _} = error -> error
    end
  end

  defp recover_prepared_departure(player_id) do
    case SessionManager.fetch_player(SessionManager, player_id) do
      {:ok, session} ->
        with :ok <- recover_tactical_cleanup(session.id) do
          # Tactical recovery may have already closed the previous session.
          case SessionManager.fetch_player(SessionManager, player_id) do
            :error ->
              :ok

            {:ok, remaining} ->
              case Simulation.pending_disconnect?(remaining.id) do
                {:ok, true} -> disconnect(remaining.id)
                {:ok, false} -> :ok
                error -> error
              end
          end
        end

      :error ->
        :ok
    end
  end

  defp recover_tactical_cleanup(session_id) do
    case Simulation.pending_tactical_cleanup(session_id) do
      {:ok, {encounter_id, outcome}} ->
        with {:ok, _} <- solar_finish_tactical(session_id, encounter_id, outcome) do
          # This old session was already frozen mid-settlement. Release it
          # before admitting another authenticated connection for its pilot.
          disconnect(session_id)
        end

      {:ok, nil} ->
        :ok

      error ->
        error
    end
  end

  defp settle_on_disconnect(session_id) do
    case Simulation.solar_snapshot(session_id) do
      {:ok, %{tactical_encounter: %{id: encounter_id}}} ->
        with {:ok, outcome} <- Simulation.solar_tactical_outcome(session_id, encounter_id),
             {:ok, _} <- solar_finish_tactical(session_id, encounter_id, outcome) do
          :ok
        end

      {:ok, _} ->
        case Simulation.pending_tactical_cleanup(session_id) do
          {:ok, {encounter_id, outcome}} ->
            with {:ok, _} <- solar_finish_tactical(session_id, encounter_id, outcome) do
              :ok
            end

          {:ok, nil} ->
            :ok

          error ->
            error
        end

      error ->
        error
    end
  end

  @doc """
  Settle a surrendered tactical encounter for a pilot who cannot name it.

  A paired headset has no keyboard and is never given an encounter id, so the
  encounter is resolved here from the pilot's own live session. The outcome is
  still map-verified downstream: `solar_finish_tactical/4` refuses with
  `:enemy_not_surrendered` unless the opponent really has yielded.
  """
  @spec settle_surrender_for_player(pos_integer(), keyword()) ::
          {:ok, map()} | {:error, atom()}
  def settle_surrender_for_player(player_id, opts \\ [])
      when is_integer(player_id) and player_id > 0 do
    with {:ok, session} <- SessionManager.fetch_player(SessionManager, player_id),
         {:ok, %{tactical_encounter: %{id: encounter_id}}} <-
           Simulation.solar_snapshot(session.id) do
      solar_finish_tactical(session.id, encounter_id, :surrender, opts)
    else
      :error -> {:error, :session_not_found}
      {:ok, _snapshot} -> {:error, :invalid_encounter}
      {:error, _} = error -> error
    end
  end

  @doc """
  Authenticated recovery after verified ship destruction. Retain the owned
  ship/loadout, settle a held tactical encounter, restore SOL to Earth, and
  release the old world session before the client rejoins.
  """
  def respawn(session_id) do
    server = Module.concat(SessionManager, SolarNavigation)

    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         {:ok, report} <- Simulation.ship_condition(session_id),
         :ok <- require_destroyed_for_respawn(report),
         {:ok, stats} <-
           ShipStats.calculate(
             session.player_id,
             session.ship_instance_id,
             active_configuration(session.player_id)
           ),
         :ok <- settle_respawn_encounter(session_id),
         :ok <- reconcile_respawn_story(session_id),
         :ok <-
           ShipCondition.save_verified(session.player_id, session.ship_instance_id, report.combat),
         {:ok, _navigation} <- SolarNavigation.respawn_at_earth(server, session.player_id),
         :ok <- Simulation.disconnect(session_id),
         {:ok, _restored} <-
           ShipCondition.repair_for_respawn(
             session.player_id,
             session.ship_instance_id,
             stats
           ),
         {:ok, region} <- region_for_player(session.player_id) do
      {:ok, region}
    else
      :error -> {:error, :session_not_found}
      {:error, _} = error -> error
    end
  end

  defp reconcile_respawn_story(session_id) do
    case recover_story_encounter(session_id) do
      {:error, _} = error -> error
      _ -> :ok
    end
  end

  defp require_destroyed_for_respawn(%{combat: %{status: :destroyed, hull: 0}}),
    do: :ok

  defp require_destroyed_for_respawn(_report), do: {:error, :ship_not_destroyed}

  defp settle_respawn_encounter(session_id) do
    case Simulation.solar_snapshot(session_id) do
      {:ok, %{tactical_encounter: %{id: id}}} ->
        case solar_finish_tactical(session_id, id, :defeat) do
          {:ok, _} -> :ok
          {:error, _} = error -> error
        end

      {:ok, _} ->
        :ok

      {:error, _} = error ->
        error
    end
  end

  defdelegate move(session_id, destination), to: Simulation
  defdelegate plot_course(session_id, waypoints), to: Simulation
  defdelegate stop_navigation(session_id), to: Simulation
  defdelegate solar_snapshot(session_id), to: Simulation
  defdelegate solar_set_course(session_id, destination_id), to: Simulation
  defdelegate solar_cancel_course(session_id), to: Simulation
  defdelegate solar_enter_free_flight(session_id), to: Simulation
  defdelegate solar_resume_cruise(session_id), to: Simulation

  def solar_hail(session_id, contact_id) do
    with {:ok, _communication} = result <- Simulation.solar_hail(session_id, contact_id) do
      _ = story_event(session_id, {:hail, contact_id})
      result
    end
  end

  def solar_resolve_encounter(session_id, encounter_id, choice) do
    with {:ok, navigation} = result <-
           Simulation.solar_resolve_encounter(session_id, encounter_id, choice) do
      _ =
        story_event(
          session_id,
          {:encounter_resolved, encounter_id, navigation.voyage_number}
        )

      if StoryTraffic.script_of(encounter_id) == :leaked_routes_intercept do
        with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
          finish_intercept(session.player_id, encounter_id, navigation.voyage_number, :ignored)
        end
      end

      result
    end
  end

  def solar_enter_tactical(session_id, encounter_id) do
    with {:ok, _started} = result <- Simulation.solar_enter_tactical(session_id, encounter_id) do
      _ = story_event(session_id, {:tactical_started, encounter_id})
      result
    end
  end

  @doc """
  Settle the map-verified encounter and optionally seize cargo. Cargo cannot
  be claimed from a browser-supplied manifest. The DB receipt is idempotent.
  """
  def solar_finish_tactical(session_id, encounter_id, outcome, opts \\ []) do
    with {:ok, navigation} = result <-
           settle_tactical(session_id, encounter_id, outcome, opts) do
      _ =
        story_event(
          session_id,
          {:tactical_finished, encounter_id, outcome, navigation.voyage_number}
        )

      if StoryTraffic.script_of(encounter_id) == :leaked_routes_intercept do
        with {:ok, session} <- SessionManager.fetch(SessionManager, session_id) do
          finish_intercept(session.player_id, encounter_id, navigation.voyage_number, outcome)
        end
      end

      result
    end
  end

  defp settle_tactical(session_id, encounter_id, outcome, opts) do
    server = Module.concat(SessionManager, SolarNavigation)
    claim_cargo? = Keyword.get(opts, :claim_cargo, false) == true

    if claim_cargo? and StoryTraffic.intercept?(StoryTraffic.script_of(encounter_id)) do
      {:error, :story_contact_has_no_cargo}
    else
      settle_tactical_verified(session_id, encounter_id, outcome, claim_cargo?, server)
    end
  end

  defp settle_tactical_verified(session_id, encounter_id, outcome, claim_cargo?, server) do
    Simulation.solar_finish_tactical(session_id, encounter_id, outcome,
      persist_player_condition: fn %{
                                     player_id: player_id,
                                     ship_instance_id: ship_id,
                                     combat: combat
                                   } ->
        ShipCondition.save_verified(player_id, ship_id, combat)
      end,
      persist_tactical_effect: fn player_id, id, verified_outcome, npc_report ->
        if StoryTraffic.script_of(id) == :following_money_intercept do
          case QuestCombat.settle(QuestCombat.active_catalog(), player_id, id, verified_outcome, npc_report) do
            {:error, _} = error ->
              error

            result ->
              publish_combat_progress(player_id, result)
              {:ok, %{}}
          end
        else
          persist_ordinary_tactical_effect(player_id, id, verified_outcome, npc_report, claim_cargo?, server)
        end
      end
    )
  end

  defp persist_ordinary_tactical_effect(player_id, id, verified_outcome, npc_report, claim_cargo?, server) do
        if verified_outcome == :surrender do
          # A DB receipt can outlive the temporary SOL tactical lease if map
          # cleanup failed. Replay its exact debit instead of trying to mint
          # cargo again, including if the player chooses Release on retry.
          receipt =
            case Piracy.claim_receipt(player_id, id) do
              {:ok, previous} ->
                {:ok, previous}

              {:error, :claim_not_found} when claim_cargo? ->
                with {:ok, source} <- SolarNavigation.tactical_contact(server, player_id, id),
                     true <-
                       source.contact_id == npc_report.contact_id and
                         source.voyage_number == npc_report.voyage_number and
                         source.encounter_id == npc_report.encounter_id do
                  Piracy.seize_surrender(player_id, source)
                else
                  false -> {:error, :tactical_claim_mismatch}
                  error -> error
                end

              {:error, :claim_not_found} ->
                {:ok, %{}}
            end

          with {:ok, effect} <- receipt do
            if Map.has_key?(effect, :faction_id) do
              with :ok <-
                     SolarNavigation.set_faction_standing(
                       server,
                       player_id,
                       effect.faction_id,
                       effect.standing
                     ) do
                {:ok, effect}
              end
            else
              {:ok, effect}
            end
          end
        else
          {:ok, %{}}
        end
  end

  @doc "Read-only receipt for an authenticated pilot after cargo seizure."
  def cargo_claim_receipt(player_id, encounter_id) do
    Piracy.claim_receipt(player_id, encounter_id)
  end

  @doc """
  Receive a server-produced hit event, verify its local target matches the
  pilot's claimed strategic vessel, then assess a one-time civilian attack hit.
  Never accept this event type directly from a Phoenix client.
  """
  def record_tactical_hit(session_id, %{attacker_id: attacker_id, target_id: target_id, hit: true}) do
    server = Module.concat(SessionManager, SolarNavigation)

    with {:ok, session} <- SessionManager.fetch(SessionManager, session_id),
         true <- session.player_id == attacker_id,
         {:ok, navigation} <- Simulation.solar_snapshot(session_id),
         %{id: encounter_id} <- navigation.tactical_encounter,
         {:ok, source} <-
           SolarNavigation.tactical_contact(
             server,
             session.player_id,
             encounter_id
           ),
         {:ok, proof} <-
           MapServer.tactical_target_identity(
             Core.World.Registry,
             session.map_id,
             session.id,
             session.entity_id,
             target_id
           ),
         true <-
           proof == %{
             contact_id: source.contact_id,
             voyage_number: source.voyage_number,
             encounter_id: source.encounter_id
           },
         {:ok, consequence} <- Piracy.record_attack(session.player_id, source),
         :ok <-
           SolarNavigation.set_faction_standing(
             server,
             session.player_id,
             consequence.faction_id,
             consequence.standing
           ) do
      {:ok, consequence}
    else
      false -> {:error, :unrelated_attack}
      nil -> {:error, :no_tactical_target}
      :error -> {:error, :unknown_session}
      {:error, _} = error -> error
      _ -> {:error, :unrelated_attack}
    end
  end

  def record_tactical_hit(_session_id, _payload), do: {:error, :unrelated_attack}
  defdelegate flight_controls(session_id, input), to: Simulation
  defdelegate select_target(session_id, target_id), to: Simulation
  defdelegate clear_target(session_id), to: Simulation
  defdelegate engage_combat(session_id), to: Simulation
  defdelegate disengage_combat(session_id), to: Simulation
  defdelegate toggle_laser_fire(session_id), to: Simulation
  defdelegate activate_action(session_id, slot), to: Simulation
  defdelegate attack(session_id), to: Simulation
  defdelegate fire_ready_weapon(session_id), to: Simulation

  def fire_ready_weapon(session_id, input) when is_map(input),
    do: Simulation.fire_ready_weapon(session_id, input, [])

  @spec action_hotbar() :: [Core.Combat.ActionCatalog.slot()]
  def action_hotbar, do: Core.Combat.ActionCatalog.hotbar()

  @spec snapshot(String.t()) :: {:ok, map()} | {:error, term()}
  def snapshot(map_id \\ MapDefinition.starting_map_id()), do: Simulation.snapshot(map_id)

  @spec tick(String.t()) :: {:ok, map()} | {:error, term()}
  def tick(map_id \\ MapDefinition.starting_map_id()), do: Simulation.tick(map_id)

  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(map_id \\ MapDefinition.starting_map_id()) do
    Phoenix.PubSub.subscribe(SpaceNova.PubSub, PubSub.topic(map_id))
  end

  @spec player_status(pos_integer(), 1 | 2) :: {:ok, map()} | {:error, term()}
  def player_status(user_id, config_no \\ 1)
      when is_integer(user_id) and config_no in [1, 2] do
    with %PlayerAccount{} = account <- Accounts.get_player_account!(user_id),
         {:ok, player_ship} <- Fleet.get_active_ship(user_id),
         %{} = loadout <- Loadouts.get_loadout(player_ship.id, config_no),
         {:ok, stats} <- ShipStats.calculate(user_id, player_ship.id, config_no),
         {:ok, ship} <- Core.Ships.Catalog.fetch(player_ship.ship_id) do
      {:ok,
       %{
         pilot: summarize_player(account),
         ship: %{id: ship.id, name: ship.name},
         stats: Map.from_struct(stats),
         configuration: %{
           number: config_no,
           lasers: equipment_slots(loadout.lasers),
           generators: equipment_slots(loadout.generators),
           drones: equipment_slots(loadout.drones)
         }
       }}
    else
      nil -> {:error, :loadout_not_found}
      error -> error
    end
  rescue
    Ecto.NoResultsError -> {:error, :player_not_found}
  end

  @spec player_summaries([pos_integer()]) :: %{optional(pos_integer()) => map()}
  def player_summaries(player_ids) when is_list(player_ids) do
    player_ids
    |> Accounts.get_player_accounts()
    |> Map.new(fn account -> {account.id, summarize_player(account)} end)
  end

  @spec player_summary(pos_integer()) :: map() | nil
  def player_summary(player_id) when is_integer(player_id) do
    case Accounts.get_player_accounts([player_id]) do
      [account] -> summarize_player(account)
      [] -> nil
    end
  end

  defp summarize_player(%PlayerAccount{} = account) do
    %{
      id: account.id,
      pilot_name: account.pilot_name,
      username: account.username,
      faction_id: account.faction_id
    }
  end

  defp equipment_slots(equipment) when is_map(equipment) do
    ["ship", "drones", "slots"]
    |> Enum.flat_map(fn location ->
      equipment
      |> Map.get(location, [])
      |> Enum.with_index(1)
      |> Enum.flat_map(fn
        {nil, _slot} -> []
        {item_id, slot} -> [equipment_slot(item_id, location, slot)]
      end)
    end)
  end

  defp equipment_slots(_slots), do: []

  defp equipment_slot(item_id, location, slot) do
    case Core.Equipment.Catalog.fetch(item_id) do
      {:ok, item} ->
        %{
          location: location,
          slot: slot,
          id: item.id,
          name: item.name,
          category: item.category
        }

      :error ->
        %{location: location, slot: slot, id: item_id, name: item_id, category: :unknown}
    end
  end
end
