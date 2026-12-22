defmodule SpaceNovaWeb.WorldChannel do
  use SpaceNovaWeb, :channel
  require Logger

  alias Core.Universe.Stations
  alias SpaceNova.World
  alias SpaceNova.Story
  alias SpaceNova.Story.Gateway

  alias SpaceNovaWeb.{WorldStreamDelta, WorldStreamPolicy}

  @impl true
  def join("world:" <> map_id, payload, %{assigns: %{socket_role: :pilot}} = socket) do
    player_id = socket.assigns.current_player_id
    configuration = World.active_configuration(player_id)

    with {:ok, region} <- World.region_for_player(player_id) do
      if region.map_id != map_id do
        {:error, %{reason: "region_redirect", map_id: region.map_id}}
      else
        with :ok <- World.subscribe(map_id),
             :ok <- World.subscribe("sol"),
             {:ok, status} <- World.player_status(player_id, configuration),
             {:ok, session} <- World.connect(player_id, configuration, map_id: map_id) do
          finish_join(socket, map_id, session, status, payload)
        else
          {:error, reason} -> {:error, %{reason: error_reason(reason)}}
        end
      end
    else
      {:error, reason} -> {:error, %{reason: error_reason(reason)}}
    end
  end

  def join("world:" <> _map_id, _payload, _socket) do
    {:error, %{reason: "map_not_found"}}
  end

  @impl true
  def handle_in("move", %{"x" => x, "y" => y, "z" => z}, socket)
      when is_number(x) and is_number(y) and is_number(z) do
    case World.move(socket.assigns.world_session_id, %{x: x, y: y, z: z}) do
      {:ok, entity} -> {:reply, {:ok, %{entity: entity}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("move", %{"x" => x, "y" => y}, socket)
      when is_number(x) and is_number(y) do
    case World.move(socket.assigns.world_session_id, %{x: x, y: y}) do
      {:ok, entity} -> {:reply, {:ok, %{entity: entity}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # Coarse public geographic data only. This request never changes pilot
  # position, grants surface access, or accepts client collision claims.
  def handle_in("terrain_tiles", payload, socket) do
    now = System.monotonic_time(:millisecond)
    last = socket.assigns[:terrain_tiles_at]

    if is_integer(last) and now - last < 500 do
      {:reply, {:error, %{reason: "rate_limited"}}, socket}
    else
      socket = assign(socket, :terrain_tiles_at, now)

      case SpaceNovaWeb.TerrainStore.request(payload) do
        {:ok, result} -> {:reply, {:ok, result}, socket}
        {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
      end
    end
  end

  # Death is map-verified from the authenticated session. Client-supplied
  # coordinates, ship IDs, and map names have no authority over respawn.
  def handle_in("respawn", _payload, socket) do
    case World.respawn(socket.assigns.world_session_id) do
      {:ok, region} ->
        {:reply, {:ok, %{map_id: region.map_id, location_id: "earth"}},
         assign(socket, :world_session_id, nil)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("move", _payload, socket) do
    {:reply, {:error, %{reason: "invalid_destination"}}, socket}
  end

  def handle_in("plot_course", %{"waypoints" => waypoints}, socket) do
    case World.plot_course(socket.assigns.world_session_id, waypoints) do
      {:ok, entity} -> {:reply, {:ok, %{entity: entity}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("plot_course", _payload, socket) do
    {:reply, {:error, %{reason: "invalid_course"}}, socket}
  end

  def handle_in("solar_set_course", %{"body_id" => body_id}, socket)
      when is_binary(body_id) do
    case World.solar_set_course(socket.assigns.world_session_id, body_id) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_set_course", %{"point" => point}, socket) when is_map(point) do
    case World.solar_set_course(socket.assigns.world_session_id, point) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_set_course", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_solar_destination"}}, socket}

  def handle_in("solar_enter_free_flight", _payload, socket) do
    case World.solar_enter_free_flight(socket.assigns.world_session_id) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_resume_cruise", _payload, socket) do
    case World.solar_resume_cruise(socket.assigns.world_session_id) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_cancel_course", _payload, socket) do
    case World.solar_cancel_course(socket.assigns.world_session_id) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in(
        "solar_resolve_encounter",
        %{"encounter_id" => id, "choice" => "continue"},
        socket
      )
      when is_binary(id) do
    case World.solar_resolve_encounter(socket.assigns.world_session_id, id, :continue) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_resolve_encounter", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_encounter_choice"}}, socket}

  def handle_in("solar_enter_encounter", %{"encounter_id" => id}, socket)
      when is_binary(id) do
    case World.solar_enter_tactical(socket.assigns.world_session_id, id) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_enter_encounter", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_encounter"}}, socket}

  def handle_in("solar_retreat_encounter", %{"encounter_id" => id}, socket)
      when is_binary(id) do
    case World.solar_finish_tactical(socket.assigns.world_session_id, id, :retreat) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_retreat_encounter", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_encounter"}}, socket}

  def handle_in("solar_accept_surrender", %{"encounter_id" => id}, socket)
      when is_binary(id) do
    case World.solar_finish_tactical(socket.assigns.world_session_id, id, :surrender) do
      {:ok, navigation} -> {:reply, {:ok, %{navigation: navigation}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_accept_surrender", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_encounter"}}, socket}

  # A distinct deliberate piracy choice: verified surrender is mandatory,
  # the player never supplies an item, quantity, faction, or target ship.
  def handle_in("solar_seize_cargo", %{"encounter_id" => id}, socket)
      when is_binary(id) do
    case World.solar_finish_tactical(socket.assigns.world_session_id, id, :surrender,
           claim_cargo: true
         ) do
      {:ok, navigation} ->
        receipt = World.cargo_claim_receipt(socket.assigns.current_player_id, id)

        case receipt do
          {:ok, cargo} ->
            {:reply, {:ok, %{navigation: navigation, claim: cargo}}, socket}

          {:error, reason} ->
            {:reply, {:error, %{reason: error_reason(reason)}}, socket}
        end

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_seize_cargo", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_encounter"}}, socket}

  def handle_in("solar_hail", %{"contact_id" => id}, socket)
      when is_binary(id) do
    case World.solar_hail(socket.assigns.world_session_id, id) do
      {:ok, communication} -> {:reply, {:ok, %{communication: communication}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("solar_hail", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_contact"}}, socket}

  # Pilot session identity, docking position, and berth are always server-owned.
  def handle_in("station_dock", _payload, socket) do
    socket = clear_station_offer(socket)

    case World.dock(socket.assigns.world_session_id) do
      {:ok, status} -> {:reply, {:ok, status}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # Movement intents belong to the authenticated world session, never to
  # a caller-supplied player ID, room, destination or absolute position.
  def handle_in("station_pilots", _payload, socket) do
    now = System.monotonic_time(:millisecond)
    last = socket.assigns[:station_pilots_at]

    if is_integer(last) and now - last < 350 do
      {:reply, {:error, %{reason: "rate_limited"}}, socket}
    else
      socket = assign(socket, :station_pilots_at, now)

      case SpaceNovaWeb.StationPilots.snapshot(
             socket.assigns.current_player_id,
             socket.assigns.world_session_id,
             socket.assigns[:station_pilot_names] || %{}
           ) do
        {:ok, avatars, names} ->
          {:reply, {:ok, %{avatars: avatars}}, assign(socket, :station_pilot_names, names)}

        {:error, reason} ->
          {:reply, {:error, %{reason: reason}}, assign(socket, :station_pilot_names, %{})}
      end
    end
  end

  def handle_in("station_walk", input, socket) when is_map(input) do
    socket =
      if (input["mode"] == "compiled_pose_v1" and is_list(input["path"]) and input["path"] != []) or Enum.any?(["forward", "strafe", "turn"], fn key ->
           is_number(input[key]) and input[key] != 0
         end),
         do: clear_station_offer(socket),
         else: socket

    case World.station_walk(socket.assigns.world_session_id, input) do
      {:ok, accepted} -> {:reply, {:ok, accepted}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_look", input, socket) when is_map(input) do
    case World.station_look(socket.assigns.world_session_id, input) do
      {:ok, accepted} -> {:reply, {:ok, accepted}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # Non-map input must not crash the authenticated channel process.
  def handle_in("station_walk", _input, socket),
    do: {:reply, {:error, %{reason: "invalid_station_controls"}}, socket}

  def handle_in("station_look", _input, socket),
    do: {:reply, {:error, %{reason: "invalid_station_look"}}, socket}

  # Repairs are authenticated server operations, not editable dialogue text.
  def handle_in("station_repair", _payload, socket) do
    case World.station_repair(socket.assigns.world_session_id) do
      {:ok, repair} -> {:reply, {:ok, repair}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # The session owns the inventory identity. The client cannot request
  # another account's items or mutate gear from Atlas/cockpit mode.
  def handle_in("pilot_inventory", _payload, socket) do
    case World.pilot_inventory(socket.assigns.world_session_id) do
      {:ok, inventory} -> {:reply, {:ok, %{inventory: inventory}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("personal_craft", input, socket) do
    case World.personal_craft(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("personal_compact", _input, socket) do
    case World.personal_compact(socket.assigns.world_session_id) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("personal_slot", input, socket) do
    socket = assign(socket, :cut_progress, nil)
    case World.personal_slot(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("surface_resources", _input, socket) do
    case World.surface_resources(socket.assigns.world_session_id) do
      {:ok, snapshot} -> {:reply, {:ok, snapshot}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("gather_surface_resource", input, socket) do
    case World.gather_surface_resource(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("cut_surface_resource", input, socket) do
    # Never accept elapsed time or previous progress from the client.
    now = System.monotonic_time(:millisecond)
    last = socket.assigns[:cut_request_at]
    if is_integer(last) and now-last < 200 do
      {:reply, {:error, %{reason: "rate_limited"}}, assign(socket, :cut_progress, nil)}
    else
      socket = assign(socket, :cut_request_at, now)
      case World.cut_surface_resource(socket.assigns.world_session_id, input, socket.assigns[:cut_progress]) do
        {:ok, {reply, progress}} ->
          if reply.complete do
            if goal = Gateway.snapshot(socket.assigns.current_player_id),
              do: push(socket, "gateway_updated", goal)
          end

          {:reply, {:ok, reply}, assign(socket, :cut_progress, progress)}

        {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, assign(socket, :cut_progress, nil)}
      end
    end
  end

  def handle_in("cancel_surface_cut", _input, socket),
    do: {:reply, :ok, assign(socket, :cut_progress, nil)}

  def handle_in("recharge_surface_pack", _input, socket) do
    socket = assign(socket, :cut_progress, nil)
    case World.recharge_surface_pack(socket.assigns.world_session_id) do
      {:ok, reply} -> {:reply, {:ok, reply}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("surface_equipment_snapshot", _input, socket) do
    case World.surface_equipment_snapshot(socket.assigns.world_session_id) do
      {:ok, snapshot} -> {:reply, {:ok, snapshot}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("starter_research", input, socket) do
    case World.starter_research(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_descriptor", input, socket) do
    case World.construction_descriptor(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_survey", input, socket) do
    case World.construction_survey(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_place", input, socket) do
    case World.construction_place(socket.assigns.world_session_id, input) do
      {:ok, claim} -> {:reply, {:ok, claim}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_demolition_preview", input, socket) do
    case World.construction_demolition_preview(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_door", input, socket) do
    case World.construction_door(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("claim_container_open", input, socket) do
    case World.claim_container_open(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("claim_container_transfer", input, socket) do
    case World.claim_container_transfer(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("construction_demolish", input, socket) do
    case World.construction_demolish(socket.assigns.world_session_id, input) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("equipment_preview_asset", input, socket) do
    case World.surface_equipment_asset(socket.assigns.world_session_id, input) do
      {:ok, asset} -> {:reply, {:ok, asset}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("territorial_claim_place", input, socket) do
    case World.place_territorial_claim(socket.assigns.world_session_id, input) do
      {:ok, claim} -> {:reply, {:ok, claim}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("equipment_placement_preview", input, socket) do
    case World.surface_equipment_preview(socket.assigns.world_session_id, input) do
      {:ok, preview} -> {:reply, {:ok, preview}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_outfitting_purchase", %{"item_id" => item_id}, socket)
      when is_binary(item_id) do
    case World.outfitting_purchase(socket.assigns.world_session_id, item_id) do
      {:ok, receipt} -> {:reply, {:ok, receipt}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_outfitting_purchase", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_purchase"}}, socket}

  def handle_in("station_outfitting", _payload, socket) do
    case World.outfitting_snapshot(socket.assigns.world_session_id) do
      {:ok, view} -> {:reply, {:ok, %{outfitting: view}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in(
        "station_outfitting_preview",
        %{"config" => config, "kind" => kind, "slot" => slot, "item_id" => item_id},
        socket
      ) do
    case World.outfitting_preview(socket.assigns.world_session_id, config, kind, slot, item_id) do
      {:ok, preview} -> {:reply, {:ok, %{preview: preview}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_outfitting_preview", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_outfitting_command"}}, socket}

  def handle_in(
        "station_outfitting_fit",
        %{"config" => config, "kind" => kind, "slot" => slot, "item_id" => item_id},
        socket
      ) do
    case World.outfitting_fit(socket.assigns.world_session_id, config, kind, slot, item_id) do
      {:ok, result} ->
        player_id = socket.assigns.current_player_id

        case World.player_status(player_id, World.active_configuration(player_id)) do
          {:ok, player} ->
            {:reply, {:ok, Map.put(result, :player, player)}, socket}

          {:error, reason} ->
            {:reply, {:error, %{reason: error_reason(reason)}}, socket}
        end

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_outfitting_fit", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_outfitting_command"}}, socket}

  # Tarek Sol's Trade Exchange. The client names only a cargo id and a
  # whole-unit amount; prices, balances and hold capacity are server values,
  # and MapServer proves the pilot is docked at the exchange kiosk.
  def handle_in("station_trade", _payload, socket) do
    case World.trade_snapshot(socket.assigns.world_session_id) do
      {:ok, view} -> {:reply, {:ok, %{exchange: view}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in(event, %{"cargo_id" => cargo_id, "amount" => amount}, socket)
      when event in ["station_trade_sell", "station_trade_buy"] and
             is_binary(cargo_id) and is_integer(amount) and amount > 0 and
             amount <= 1_000 do
    action = if event == "station_trade_sell", do: :sell, else: :buy

    case World.trade(socket.assigns.world_session_id, action, cargo_id, amount) do
      {:ok, result} -> {:reply, {:ok, result}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in(event, _payload, socket)
      when event in ["station_trade_sell", "station_trade_buy"],
      do: {:reply, {:error, %{reason: "invalid_trade"}}, socket}

  def handle_in("station_open_door", %{"facility_id" => facility_id}, socket) do
    case World.station_open_door(socket.assigns.world_session_id, facility_id) do
      {:ok, status} -> {:reply, {:ok, status}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("station_open_door", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_door"}}, socket}

  # Scripted conversation context is server-owned and single use, just like
  # the legacy offer. The adapter rechecks the actual station and NPC.
  def handle_in("station_talk", %{"attendant_id" => id, "topic" => topic}, socket)
      when is_binary(id) and is_binary(topic) do
    if SpaceNova.Quest.Station.scripted_topic?(topic),
      do: scripted_station_talk(id, topic, socket),
      else: legacy_station_talk(id, topic, socket)
  end

  def handle_in("station_talk", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_station_dialogue"}}, clear_station_offer(socket)}

  def handle_in("station_dialogue_close", _payload, socket),
    do: {:reply, {:ok, %{}}, clear_station_offer(socket)}

  def handle_in("station_launch", _payload, socket) do
    socket = clear_station_offer(socket)

    case World.launch(socket.assigns.world_session_id) do
      {:ok, status} -> {:reply, {:ok, status}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # Mission issuance is an explicit authenticated NPC conversation.
  # Its acceptance token is bound to this channel instance and cannot be
  # forged using the previous generic HUD story_action command.
  def handle_in("story_dispatch_offer", _payload, socket) do
    case World.dispatcher_offer(socket.assigns.world_session_id) do
      {:ok, offer} ->
        {:reply, {:ok, %{offer: offer}}, assign(socket, :dispatch_offer, true)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("story_dispatch_accept", _payload, %{assigns: %{dispatch_offer: true}} = socket) do
    case World.dispatcher_accept(socket.assigns.world_session_id) do
      {:ok, story} ->
        {:reply, {:ok, %{story: story}}, assign(socket, :dispatch_offer, false)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("story_dispatch_accept", _payload, socket),
    do: {:reply, {:error, %{reason: "dispatcher_contact_required"}}, socket}

  # Declining explicitly revokes the conversation-scoped acceptance token.
  def handle_in("story_dispatch_decline", _payload, socket),
    do: {:reply, {:ok, %{}}, assign(socket, :dispatch_offer, false)}

  # Channel-owned token binds the local contact to session, voyage and topic.
  def handle_in("story_contact_open", _payload, socket) do
    socket = assign(socket, :local_story_contact, nil)

    case World.local_story_contact(socket.assigns.world_session_id) do
      {:ok, contact, token} ->
        {:reply, {:ok, %{contact: contact}}, assign(socket, :local_story_contact, token)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("story_contact_talk", %{"topic" => topic}, socket) when is_binary(topic) do
    token = socket.assigns[:local_story_contact]
    socket = assign(socket, :local_story_contact, nil)

    if is_nil(token) do
      {:reply, {:error, %{reason: "local_story_contact_required"}}, socket}
    else
      case World.local_story_talk(socket.assigns.world_session_id, token, topic) do
        {:ok, response} -> {:reply, {:ok, response}, socket}
        {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
      end
    end
  end

  def handle_in("story_contact_talk", _payload, socket),
    do:
      {:reply, {:error, %{reason: "local_story_contact_required"}},
       assign(socket, :local_story_contact, nil)}

  def handle_in("story_contact_close", _payload, socket),
    do: {:reply, {:ok, %{}}, assign(socket, :local_story_contact, nil)}

  # The HUD can skip/resume; it cannot issue or accept a contract.
  def handle_in("story_action", %{"action" => action}, socket) when is_binary(action) do
    case World.story_action(socket.assigns.world_session_id, action) do
      {:ok, story} -> {:reply, {:ok, %{story: story}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("story_action", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_story_action"}}, socket}

  def handle_in("stop_navigation", _payload, socket) do
    case World.stop_navigation(socket.assigns.world_session_id) do
      {:ok, entity} -> {:reply, {:ok, %{entity: entity}}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("flight_controls", input, socket) when is_map(input) do
    # No full entity acknowledgement on opt-in delta streams. The immediate
    # movement_delta event and the next authoritative tick convey its state.
    case World.flight_controls(socket.assigns.world_session_id, input) do
      {:ok, entity} ->
        payload =
          if socket.assigns[:world_stream] == :delta_v1,
            do: %{accepted: true},
            else: %{entity: entity}

        {:reply, {:ok, payload}, story_flight_controls(socket, entity, input)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("select_target", %{"target_id" => target_id}, socket)
      when is_binary(target_id) do
    case World.select_target(socket.assigns.world_session_id, target_id) do
      {:ok, selection} -> {:reply, {:ok, selection}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("select_target", _payload, socket) do
    {:reply, {:error, %{reason: "invalid_target"}}, socket}
  end

  def handle_in("clear_target", _payload, socket) do
    case World.clear_target(socket.assigns.world_session_id) do
      {:ok, selection} -> {:reply, {:ok, selection}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("engage_combat", _payload, socket) do
    case World.engage_combat(socket.assigns.world_session_id) do
      {:ok, engagement} -> {:reply, {:ok, engagement}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("disengage_combat", _payload, socket) do
    case World.disengage_combat(socket.assigns.world_session_id) do
      {:ok, engagement} -> {:reply, {:ok, engagement}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("toggle_laser_fire", _payload, socket) do
    case World.toggle_laser_fire(socket.assigns.world_session_id) do
      {:ok, engagement} -> {:reply, {:ok, engagement}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("activate_action", %{"slot" => slot}, socket) when is_integer(slot) do
    case World.activate_action(socket.assigns.world_session_id, slot) do
      {:ok, activation} -> {:reply, {:ok, activation}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("activate_action", _payload, socket) do
    {:reply, {:error, %{reason: "invalid_action_slot"}}, socket}
  end

  def handle_in("fire_ready_weapon", input, socket) when is_map(input) do
    # Authenticated session still determines pilot, weapon and collision.
    # Recent, bounded client orientation determines the pilot's shot aim.
    case World.fire_ready_weapon(socket.assigns.world_session_id, input) do
      {:ok, shot} -> {:reply, {:ok, shot}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  def handle_in("fire_ready_weapon", _payload, socket),
    do: {:reply, {:error, %{reason: "invalid_shot_aim"}}, socket}

  def handle_in("laser_attack", _payload, socket) do
    case World.attack(socket.assigns.world_session_id) do
      {:ok, attack} -> {:reply, {:ok, attack}, socket}
      {:error, reason} -> {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  # A client may request resynchronization only for its authenticated map.
  # Separate, bounded on-demand stream: only Atlas clients poll it.
  def handle_in("atlas_pilots", _payload, socket) do
    now = System.monotonic_time(:millisecond)
    last = socket.assigns[:atlas_pilots_at]

    if is_integer(last) and now - last < 1_500 do
      {:reply, {:error, %{reason: "rate_limited"}}, socket}
    else
      socket = assign(socket, :atlas_pilots_at, now)

      case SpaceNovaWeb.AtlasPilots.snapshot(
             socket.assigns.current_player_id,
             socket.assigns.world_session_id
           ) do
        {:ok, pilots} -> {:reply, {:ok, %{pilots: pilots}}, socket}
        {:error, reason} -> {:reply, {:error, %{reason: reason}}, socket}
      end
    end
  end

  def handle_in(
        "world_resync",
        _payload,
        %{assigns: %{world_stream: :delta_v1, map_id: map_id}} = socket
      ) do
    case World.snapshot(map_id) do
      {:ok, map} ->
        map = WorldStreamPolicy.strip_private(map, socket.assigns.current_player_id)

        {:reply, {:ok, %{map: map}},
         socket |> assign(:world_baseline, map) |> assign(:movement_previews, %{})}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  @impl true
  def handle_info(
        {:world_state, %{tick: tick} = map},
        %{assigns: %{world_stream: :delta_v1, world_baseline: %{tick: base} = old}} = socket
      ) do
    if tick > base do
      # Apply per-pilot spatial relevance ONLY to visual motion. The owned ship,
      # nearby ships, damage and tactical state always replicate immediately.
      map = WorldStreamPolicy.strip_private(map, socket.assigns.current_player_id)
      projected = WorldStreamPolicy.project(map, old, socket.assigns.current_player_id)
      delta = WorldStreamDelta.between(old, projected)

      if WorldStreamPolicy.transmit?(delta, map.tick_ms) do
        push(socket, "world_delta", delta)
        {:noreply, assign(socket, :world_baseline, projected)}
      else
        # Keep the last *transmitted* baseline; subsequent updates are diffed
        # against what the client actually has, not the untransmitted tick.
        {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  # The next world_delta is broadcast in the same ordered MapServer tick.
  # Forwarding a complete NPC entity here would duplicate that payload.
  def handle_info(
        {:npc_movement_started, _entity},
        %{assigns: %{world_stream: :delta_v1}} = socket
      ) do
    {:noreply, socket}
  end

  # Flight-control input is acknowledged immediately. Send only changed
  # presentation fields, suppressing repeated mouse-control heartbeats and
  # distant ship previews; authoritative position remains tick-driven.
  def handle_info(
        {:movement_started, entity},
        %{assigns: %{world_stream: :delta_v1}} = socket
      ) do
    own =
      Enum.find(socket.assigns.world_baseline.entities, fn candidate ->
        Map.get(candidate, :player_id) == socket.assigns.current_player_id
      end)

    if own && Map.get(entity, :id) != own.id &&
         not WorldStreamPolicy.near?(own, entity) do
      {:noreply, socket}
    else
      patch =
        Map.take(entity, [
          :id,
          :position_3d,
          :destination_3d,
          :route_waypoints_3d,
          :navigation_mode,
          :flight_mode,
          :throttle,
          :forward_speed,
          :attitude,
          :orientation,
          :angular_velocity,
          :velocity
        ])

      previews = socket.assigns[:movement_previews] || %{}

      if Map.get(previews, entity.id) === patch do
        {:noreply, socket}
      else
        push(socket, "movement_delta", patch)
        {:noreply, assign(socket, :movement_previews, Map.put(previews, entity.id, patch))}
      end
    end
  end

  @impl true
  def handle_info({:entity_joined, entity}, socket) do
    payload = Map.put(entity, :pilot, World.player_summary(entity.player_id))
    :ok = push(socket, "entity_joined", payload)
    {:noreply, socket}
  end

  # Contact lists are computed from each pilot's authenticated SOL position.
  # Do not relay another player's navigation/contact snapshot to this client.
  def handle_info(
        {:solar_navigation_updated, %{player_id: player_id} = payload},
        %{assigns: %{current_player_id: current_player_id}} = socket
      )
      when player_id == current_player_id do
    :ok = push(socket, "solar_navigation_updated", payload)
    socket = story_navigation(socket, payload.navigation)

    # World transition is a server-owned consequence of completing an actual
    # SOL voyage. Client never selects map identity or spawn coordinates.
    # Resolve through the same region policy as authenticated joins. This
    # keeps the isolated legacy test sector and future system namespaces
    # consistent instead of guessing a planet map from the navigation status.
    region_map =
      case World.region_for_player(player_id) do
        {:ok, %{map_id: map_id}} -> map_id
        _ -> nil
      end

    if region_map && region_map != socket.assigns.map_id do
      :ok = push(socket, "world_region_changed", %{map_id: region_map})
    end

    {:noreply, socket}
  end

  # A close pass is private to the pilot whose SOL path intersects a
  # persistent vessel. Never broadcast another pilot's encounter details.
  def handle_info(
        {:solar_encounter_started, %{player_id: player_id} = payload},
        %{assigns: %{current_player_id: current_player_id}} = socket
      )
      when player_id == current_player_id do
    :ok = push(socket, "solar_encounter_started", payload)
    {:noreply, socket}
  end

  def handle_info({:solar_encounter_started, _payload}, socket),
    do: {:noreply, socket}

  def handle_info({:solar_navigation_updated, _payload}, socket),
    do: {:noreply, socket}

  # A player destroyed during interception loses that SOL course rather
  # than remaining indefinitely trapped in a tactical hold. This server-only
  # failure path is authorized by the map's real destroyed ship state.
  def handle_info(
        {:entity_destroyed, %{entity: %{kind: :player, player_id: player_id}} = payload},
        %{assigns: %{current_player_id: current_player_id}} = socket
      )
      when player_id == current_player_id do
    case World.solar_snapshot(socket.assigns.world_session_id) do
      {:ok, %{tactical_encounter: %{id: encounter_id}}} ->
        _ =
          World.solar_finish_tactical(
            socket.assigns.world_session_id,
            encounter_id,
            :defeat
          )

      _ ->
        :ok
    end

    :ok = push(socket, "entity_destroyed", payload)
    {:noreply, socket}
  end

  # The NPC death event comes from MapServer AFTER authoritative damage
  # and removal. Victory is verified against that map before the held SOL
  # voyage can resume; a forged client event cannot award a win.
  def handle_info({:entity_destroyed, %{entity: %{kind: :npc}} = payload}, socket) do
    case World.solar_snapshot(socket.assigns.world_session_id) do
      {:ok, %{tactical_encounter: %{id: encounter_id}}} ->
        _ =
          World.solar_finish_tactical(
            socket.assigns.world_session_id,
            encounter_id,
            :victory
          )

      _ ->
        :ok
    end

    :ok = push(socket, "entity_destroyed", payload)
    {:noreply, socket}
  end

  # This is a server-generated MapServer damage event, never a socket command.
  # Only the attacking pilot's own channel can record the faction consequence.
  def handle_info(
        {:laser_fired, %{attacker_id: attacker_id} = payload},
        %{assigns: %{current_player_id: current_player_id}} = socket
      )
      when attacker_id == current_player_id do
    case World.record_tactical_hit(socket.assigns.world_session_id, payload) do
      {:ok, %{applied?: true} = effect} ->
        push(socket, "solar_faction_hit", effect)

      _ ->
        :ok
    end

    push(socket, "laser_fired", payload)
    {:noreply, socket}
  end

  def handle_info({:laser_fired, payload}, socket) do
    # Spectators and other pilots see the laser, but do not touch the DB.
    push(socket, "laser_fired", payload)
    {:noreply, socket}
  end

  # Auto-docking happens in MapServer without a client request. Persist its
  # confirmed berth promptly here (outside the physics tick) so a crash or
  # restart doesn't accidentally return the pilot to open space.
  #
  # The campaign's docking objectives are Green Starbase objectives, so only
  # a Green Starbase berth advances them. Docking at a forward base is a
  # flight event and nothing more.
  def handle_info(
        {:station_docked, %{entity_id: player_id} = payload},
        %{assigns: %{current_player_id: player_id}} = socket
      ) do
    case World.checkpoint_location(socket.assigns.world_session_id) do
      :ok -> :ok
      {:error, reason} -> Logger.warning("Station dock checkpoint: #{inspect(reason)}")
    end

    push(socket, "station_docked", payload)

    socket =
      if Map.get(payload, :station_id) == Stations.green_id() do
        story_event_if(socket, :docked, :docked_starbase)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_info({event, payload}, socket)
      when event in [
             :entity_left,
             :movement_started,
             :world_state,
             :npc_spawned,
             :npc_movement_started,
             :npc_state_changed,
             :target_selected,
             :target_cleared,
             :combat_engaged,
             :combat_disengaged,
             :laser_fired,
             :planetary_proximity_changed,
             :station_proximity_changed,
             :station_collision,
             :station_docking_started,
             :station_docking_cancelled,
             :station_docked,
             :station_launched,
             :entity_destroyed
           ] do
    player_id = socket.assigns.current_player_id

    cond do
      event == :world_state ->
        :ok = push(socket, "world_state", WorldStreamPolicy.strip_private(payload, player_id))

      event in [:npc_spawned, :npc_movement_started, :npc_state_changed] and
          not WorldStreamPolicy.visible?(payload, player_id) ->
        :ok

      true ->
        :ok = push(socket, Atom.to_string(event), payload)
    end

    {:noreply, socket}
  end

  def handle_info({:story_join_check, navigation}, socket) do
    # Join occurs after prepared departure recovery. Reconcile orphaned
    # story combat before applying ordinary navigation/docking checks.
    socket =
      if Story.prologue_active?(socket.assigns[:story_progress]) and
           match?(%{step: 6, skipped: false}, socket.assigns[:story_progress]) do
        case World.recover_story_encounter(socket.assigns.world_session_id) do
          {:ok, %{progress: progress}} -> assign(socket, :story_progress, progress)
          _ -> socket
        end
      else
        socket
      end

    socket =
      if match?(%{chapter: "sol.leaked_routes", step: 8}, socket.assigns[:story_progress]) do
        case World.recover_intercept(socket.assigns.world_session_id) do
          {:ok, %{progress: progress}} -> assign(socket, :story_progress, progress)
          _ -> socket
        end
      else
        socket
      end

    navigation =
      case World.solar_snapshot(socket.assigns.world_session_id) do
        {:ok, fresh} -> fresh
        _ -> navigation
      end

    socket = story_navigation(socket, navigation)

    socket =
      if Story.wants?(socket.assigns[:story_progress], :docked) do
        # A dock missed while offline only counts where it was the campaign's
        # own station; a forward base berth never satisfies it.
        green = Stations.green_id()

        case World.docking_status(socket.assigns.world_session_id) do
          {:ok, %{docked: true, station_id: ^green}} ->
            story_event(socket, :docked_starbase)

          _ ->
            socket
        end
      else
        socket
      end

    {:noreply, socket}
  end

  # Story progress is private to its pilot; forward only our own.
  def handle_info(
        {:story_updated, %{player_id: player_id, story: story, progress: progress}},
        %{assigns: %{current_player_id: player_id}} = socket
      ) do
    # A legacy completion notification must not replace a newer scripted HUD.
    story =
      if story.chapter == "sol.leaked_routes" and story.complete do
        case SpaceNova.Quest.Station.story_snapshot(player_id) do
          nil ->
            story

          scripted ->
            # Preserve the existing one-shot legacy radio scene if present.
            if scene = Map.get(story, :scene),
              do: Map.put(scripted, :scene, scene),
              else: scripted
        end
      else
        story
      end

    :ok = push(socket, "story_updated", story)
    {:noreply, assign(socket, :story_progress, progress)}
  end

  def handle_info({:story_updated, _payload}, socket), do: {:noreply, socket}

  def handle_info(
        {:scripted_quest_updated, %{player_id: player_id, story: story}},
        %{assigns: %{current_player_id: player_id}} = socket
      ) do
    :ok = push(socket, "story_updated", story)
    {:noreply, socket}
  end

  def handle_info({:scripted_quest_updated, _payload}, socket), do: {:noreply, socket}

  # A low-frequency authoritative pose checkpoint protects against killed
  # clients/VMs. MapServer's fast simulation tick never performs SQL I/O.
  @impl true
  def handle_info(:pilot_location_checkpoint, socket) do
    if session_id = socket.assigns[:world_session_id] do
      case World.checkpoint_location(session_id) do
        :ok -> :ok
        {:error, reason} -> Logger.warning("Pilot pose checkpoint: #{inspect(reason)}")
      end

      Process.send_after(self(), :pilot_location_checkpoint, 10_000)
    end

    {:noreply, socket}
  end

  @impl true
  def terminate(_reason, socket) do
    case socket.assigns[:world_session_id] do
      nil -> :ok
      session_id -> World.disconnect(session_id)
    end

    :ok
  end

  defp finish_join(socket, map_id, session, status, payload) do
    with {:ok, snapshot} <- World.snapshot(map_id),
         {:ok, solar_navigation} <- World.solar_snapshot(session.id) do
      snapshot = WorldStreamPolicy.strip_private(snapshot, socket.assigns.current_player_id)
      {story, story_progress} = join_story(socket.assigns.current_player_id)

      player_ids =
        snapshot.entities
        |> Enum.filter(&(&1.kind == :player))
        |> Enum.map(& &1.player_id)

      response = %{
        map: snapshot,
        solar_navigation: solar_navigation,
        galaxy_catalog: Core.Universe.StarSystems.all(),
        player: status,
        hotbar: World.action_hotbar(),
        pilots: World.player_summaries(player_ids),
        story: story,
        gateway: if(map_id == "sol:earth", do: Gateway.snapshot(socket.assigns.current_player_id))
      }

      # The parked ship is intentionally absent from the world entity stream.
      # Send its own condition privately, including when reconnecting while docked.
      response =
        case World.ship_condition(session.id) do
          {:ok, combat} -> Map.put(response, :ship_condition, combat)
          _ -> response
        end

      delta? = Map.get(payload, "stream") == "delta_v1"
      response = if delta?, do: Map.put(response, :stream, "delta_v1"), else: response

      Process.send_after(self(), :pilot_location_checkpoint, 10_000)
      # After the join reply: re-offer the current navigation and berth to
      # the story engine, so an arrival or dock missed while offline counts.
      send(self(), {:story_join_check, solar_navigation})

      {:ok, response,
       socket
       |> assign(:map_id, map_id)
       |> assign(:world_session_id, session.id)
       |> assign(:world_stream, if(delta?, do: :delta_v1, else: :full))
       |> assign(:world_baseline, snapshot)
       |> assign(:movement_previews, %{})
       |> assign(:story_progress, story_progress)
       |> assign(:story_nav_key, nil)}
    else
      {:error, reason} ->
        _result = World.disconnect(session.id)
        {:error, %{reason: error_reason(reason)}}
    end
  end

  # -- Story hooks ----------------------------------------------------------
  # The channel only pre-filters with the pure engine so high-rate events
  # (flight heartbeats, navigation ticks) skip the database when the
  # current step cannot use them. SpaceNova.Story decides under a row lock.

  defp join_story(player_id) do
    story = World.story_snapshot(player_id)
    {story, SpaceNova.Story.progress(player_id)}
  rescue
    error ->
      Logger.warning("story unavailable at join: " <> Exception.message(error))
      {nil, nil}
  end

  defp story_flight_controls(socket, entity, input) do
    if Story.wants?(socket.assigns[:story_progress], :flight_controls) do
      confirmed = %{
        throttle: abs(number(Map.get(entity, :throttle))) > 0.05,
        rotation: Enum.any?(["yaw", "pitch", "roll"], &(abs(number(input[&1])) > 0.05))
      }

      if confirmed.throttle or confirmed.rotation,
        do: story_event(socket, {:flight_controls, confirmed}),
        else: socket
    else
      socket
    end
  end

  defp story_navigation(socket, navigation) when is_map(navigation) do
    progress = socket.assigns[:story_progress]
    key = {Map.get(navigation, :status), Map.get(navigation, :location_id)}
    arrived? = key != socket.assigns[:story_nav_key] and elem(key, 0) == :idle

    socket = assign(socket, :story_nav_key, key)

    combat_key = {
      Map.get(navigation, :voyage_number),
      Map.get(navigation, :status),
      Map.get(navigation, :pending_encounter),
      Map.get(navigation, :tactical_encounter),
      Map.get(navigation, :free_flight),
      Map.get(navigation, :logout_paused)
    }

    if combat_key != socket.assigns[:scripted_combat_key] or
         Core.Universe.StoryTraffic.intercept_route?(:following_money_intercept, navigation) do
      _ = World.advance_scripted_combat(socket.assigns.world_session_id)
    end

    socket = assign(socket, :scripted_combat_key, combat_key)

    cond do
      match?(%{chapter: "sol.leaked_routes", step: 8, skipped: false}, progress) and
        Core.Universe.StoryTraffic.intercept_route?(navigation) and
          (progress.flags["intercept_voyage"] != navigation.voyage_number or
             (progress.flags["intercept_staged"] != true and
                is_nil(progress.flags["intercept_failed"]))) ->
        case World.advance_intercept(socket.assigns.world_session_id) do
          {:ok, %{progress: next}} -> assign(socket, :story_progress, next)
          _ -> socket
        end

      Story.wants?(progress, :navigation) and
          (arrived? or Story.preview(progress, {:navigation, navigation}) != :ignore) ->
        story_event(socket, {:navigation, navigation})

      true ->
        socket
    end
  end

  defp story_navigation(socket, _navigation), do: socket

  defp story_event_if(socket, kind, event) do
    if Story.wants?(socket.assigns[:story_progress], kind),
      do: story_event(socket, event),
      else: socket
  end

  defp story_event(socket, event) do
    case World.story_event(socket.assigns.world_session_id, event) do
      {:ok, %{progress: progress}} -> assign(socket, :story_progress, progress)
      _ -> socket
    end
  end

  defp number(value) when is_number(value), do: value
  defp number(_value), do: 0.0

  defp error_reason(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp error_reason(reason), do: inspect(reason)

  defp clear_station_offer(socket) do
    socket
    |> assign(:station_story_offer, false)
    |> assign(:scripted_quest_context, nil)
  end

  defp scripted_station_talk(id, topic, socket) do
    previous = socket.assigns[:scripted_quest_context]
    socket = clear_station_offer(socket)

    case SpaceNova.Quest.Station.talk(
           socket.assigns.world_session_id,
           socket.assigns.current_player_id,
           id,
           topic,
           previous
         ) do
      {:ok, response, context} ->
        # Publish only after the station adapter's transaction has returned.
        # Legacy story_progress stays separate from the scripted HUD.
        {story, response} = Map.pop(response, :story)
        if story, do: push(socket, "story_updated", story)

        {:reply, {:ok, response}, assign(socket, :scripted_quest_context, context)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end

  defp legacy_station_talk(id, topic, socket) do
    offered = socket.assigns[:station_story_offer]
    socket = clear_station_offer(socket)

    result =
      case topic do
        "gateway." <> _ ->
          with {:ok, reply} <- World.station_talk(socket.assigns.world_session_id, id, "greeting") do
            Gateway.action(socket.assigns.current_player_id, reply, topic, offered)
          end

        transfer when transfer in ["board_surface", "return_orbit"] ->
          World.surface_transfer(socket.assigns.world_session_id, id, transfer)

        "leaked_routes.accept_station_records"
        when offered == "leaked_routes.offer_station_records" and id == "missions" ->
          World.accept_station_story(socket.assigns.world_session_id, id)

        "leaked_routes.accept_follow_copy"
        when offered == "leaked_routes.offer_follow_copy" and id == "missions" ->
          World.accept_station_story(socket.assigns.world_session_id, id, :accept_follow_copy)

        accept
        when accept in [
               "leaked_routes.accept_station_records",
               "leaked_routes.accept_follow_copy"
             ] ->
          {:error, :station_contact_required}

        _ ->
          with {:ok, reply} <- World.station_talk(socket.assigns.world_session_id, id, topic) do
            {:ok, Gateway.dialogue(socket.assigns.current_player_id, reply)}
          end
      end

    case result do
      {:ok, response} ->
        offered =
          if id == "missions" and
               topic in [
                 "leaked_routes.offer_station_records",
                 "leaked_routes.offer_follow_copy"
               ],
             do: topic,
             else: Gateway.offer(response)

        {:reply, {:ok, response}, assign(socket, :station_story_offer, offered)}

      {:error, reason} ->
        {:reply, {:error, %{reason: error_reason(reason)}}, socket}
    end
  end
end
