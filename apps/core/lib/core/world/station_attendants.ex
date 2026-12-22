defmodule Core.World.StationAttendants do
  @moduledoc """
  Scripted, stationary station personnel. These are conversational service
  contacts, NOT tactical NPC ships. All interaction eligibility is checked
  against a MapServer-owned pilot position and authenticated docked ship.

  Dialogue is read-only. Repair is a separate authenticated service action.

  Rosters are keyed by canonical station identifier (`Core.Universe.Stations`).
  A contact id is local to its station and is not a global character registry:
  the same service key may occur at another station without naming the same
  person, so every lookup here is scoped by station and a pilot can only ever
  reach the roster of the station they are actually berthed at.

  A station appearing here does not grant it service authority. Kiosk
  transactions, refits and hull repair are authorized separately in MapServer;
  a station whose posts are conversational has dialogue and nothing else.
  """

  @interaction_radius 12.0
  @green_contacts [
    %{
      id: "repair",
      room_id: "repair_bay",
      name: "Mara Venn",
      role: "Repair Engineer",
      x: -49.0,
      z: -143.0,
      color: 0x68B98A,
      greeting:
        "Welcome to Repairs. I inspect hull integrity and shield condition before authorizing any work.",
      topics: [
        %{id: "condition", label: "Inspect my ship's condition"},
        %{id: "repair", label: "Restore hull and shields (complimentary)"},
        %{id: "work", label: "How will repairs work?"}
      ],
      responses: %{
        "work" =>
          "During station commissioning, hull and shield repairs are complimentary. I can restore your docked ship here; no credits are deducted.",
        "repair" => "Mara can restore your docked hull and shields. No credits are charged."
      }
    },
    %{
      id: "trade",
      room_id: "trade_exchange",
      name: "Tarek Sol",
      role: "Trade Broker",
      x: 49.0,
      z: -143.0,
      color: 0x56BBCB,
      greeting: "This is the Trade Exchange. Cargo comes and goes with our visiting traders.",
      topics: [
        %{id: "console", label: "Open trade console"},
        %{id: "market", label: "What goods do you trade?"},
        %{id: "prices", label: "Can I see live prices?"}
      ],
      responses: %{
        "console" =>
          "Opening the trading desk. I buy any legal cargo in your hold, and sell common goods from our own stock. Every trade is settled against your verified credits.",
        "market" =>
          "I'll take anything you bring in: ore, mail, salvage, research data. I only stock common goods myself: methane, hydrogen cells, titanium, parts, brandy, refined minerals and dilithium.",
        "prices" =>
          "Prices are fixed by the exchange and posted on the trading desk. What I sell always costs more than what I pay, so the profit is in what you bring me."
      }
    },
    %{
      id: "outfitting",
      room_id: "outfitting",
      name: "Ilya Quill",
      role: "Ship Outfitter",
      x: -49.0,
      z: -181.0,
      color: 0xB7C86B,
      greeting:
        "Outfitting counter. Weapons, shields, generators, and equipment belong on the right mounting points.",
      topics: [
        %{id: "console", label: "Open outfitting console"},
        %{id: "equipment", label: "What equipment can I install?"},
        %{id: "fitting", label: "How do fittings work?"}
      ],
      responses: %{
        "console" =>
          "Opening the authenticated outfitting console. Bring owned lasers, speed generators, or shield generators; purchases are made at the outfitting counter using verified credits.",
        "equipment" =>
          "I can fit gear you already own: lasers, shield generators, and speed generators. Your ship's hardpoints determine how many are available.",
        "fitting" =>
          "Both configurations are saved separately. I check berth, station position, inventory ownership, and each hull's hardpoint capacity before installing or removing gear."
      }
    },
    %{
      id: "resupply",
      room_id: "resupply",
      name: "Sera Vale",
      role: "Supply Officer",
      x: 49.0,
      z: -181.0,
      color: 0x86C775,
      greeting: "Supply depot. We provision spacecraft for the next run.",
      topics: [
        %{id: "stock", label: "What supplies are available?"},
        %{id: "replenish", label: "Can you replenish my ship?"}
      ],
      responses: %{
        "stock" =>
          "This depot will distribute consumables, ammunition, and other stocked provisions as each system becomes available.",
        "replenish" =>
          "Automatic replenishment is not commissioned yet. Nothing will be deducted from your account or applied to your ship."
      }
    },
    %{
      id: "missions",
      room_id: "mission_office",
      name: "Juno Rook",
      role: "Mission Liaison",
      x: -16.0,
      z: -211.0,
      color: 0x8CA8DD,
      greeting:
        "Mission Office. Juno Rook here. Finish your current story assignment before we discuss any further contracts.",
      topics: [
        %{id: "contracts", label: "Do you have any assignments?"},
        %{id: "rewards", label: "How are rewards handled?"}
      ],
      responses: %{
        "contracts" =>
          "We'll finish the First Run and subsequent storyline one assignment at a time. Extra contracts are not live yet. All future missions must be issued through NPC dialogue here; a station approach doesn't authorize them.",
        "rewards" =>
          "Bounties and mission rewards must be credited by the server after the objectives are verified. No reward can be claimed through dialogue alone."
      }
    },
    %{
      id: "comms",
      room_id: "communications",
      name: "Eno Kade",
      role: "Communications Officer",
      x: 16.0,
      z: -211.0,
      color: 0x69C9C5,
      greeting:
        "Communications desk. I handle station notices, contacts, and operational information.",
      topics: [
        %{id: "contacts", label: "How do I contact other ships?"},
        %{id: "station", label: "Tell me about this starbase"}
      ],
      responses: %{
        "contacts" =>
          "Use your ship's communication systems when you launch. A station contact directory will appear here after its network integration is complete.",
        "station" =>
          "You're inside Green Starbase in the SOL system. The main hangar connects through an airlock to the concourse, trading offices, maintenance, and ship services."
      }
    }
  ]

  # Mercurial Forward Base. Proposed character, not approved story design:
  # the role follows Mercury's documented faction emphasis (energy-intensive
  # industry, tight technical standards, dependent on imported consumables)
  # and the refinery's real stock profile in Core.Universe.SpaceBases.
  #
  # Operations only. This post issues no contracts, sells nothing and cannot
  # move credits or ship condition, so the forward base still has no service
  # authority of any kind. Placed in the arrival hangar, a short walk from the
  # berth so a pilot meets somebody on their first visit.
  @mercury_contacts [
    %{
      id: "operations",
      room_id: "main_hangar",
      name: "Orin Dask",
      role: "Operations Supervisor",
      x: -14.0,
      z: 30.0,
      color: 0xD08A4A,
      greeting:
        "Berth control. Orin Dask, operations. You're moored at the Mercurial Forward Base; the hull line goes live the moment you leave, so mind your clearance on the way out.",
      topics: [
        %{id: "base", label: "What is this place?"},
        %{id: "berth", label: "How does this berth work?"},
        %{id: "refinery", label: "What does the refinery produce?"},
        %{id: "services", label: "What services are available here?"}
      ],
      responses: %{
        "base" =>
          "A forward base, not a starbase. Mercury runs energy-intensive industry and holds to tight technical standards, so the refinery sits out here in its own orbit instead of down the gravity well. The concourse behind you is commissioned structure; the posts in it are not filled yet.",
        "berth" =>
          "You moor by flying up to the hull and stopping against it. Hold still and berth control brings you in after five seconds. Move off, throttle up, plot a course or engage a target and the hold drops. Come in fast and you'll take the impact first: the hull does not care that you meant to dock.",
        "refinery" =>
          "Rare ores and refined minerals, and rather more of the second than the first. Everything else we need arrives on somebody else's ship. That is the standing trouble with an industrial posting.",
        "services" =>
          "None yet. No repairs, no outfitting, no trade desk, and no contracts from me. For any of that you want Green Starbase, out between Earth and Mars. I can tell you how the berth works and what we ship; I cannot put a credit on or off your account."
      }
    }
  ]

  # The transfer itself is authorized separately by MapServer.
  @earth_contacts [
    %{
      id: "transit",
      room_id: "main_hangar",
      name: "Earth Transit Desk",
      role: "Surface Transportation",
      x: 14.0,
      z: 30.0,
      color: 0x58A8CE,
      greeting:
        "Welcome to Earth Forward Base. Your spacecraft stays berthed here while you travel to the surface. A complimentary shuttle serves the Earth arrival site.",
      topics: [
        %{id: "destinations", label: "Where can I travel?"},
        %{id: "surface_taxi", label: "Ask about a taxi to Earth"},
        %{id: "return", label: "How do I return to my ship?"},
        %{id: "board_surface", label: "Board shuttle to Earth (free)"}
      ],
      responses: %{
        "destinations" => "The shuttle connects this orbital base to the Earth arrival site.",
        "surface_taxi" =>
          "The development shuttle is complimentary. Your personal spacecraft remains in orbit. Do not attempt to descend in your personal ship.",
        "return" => "The return shuttle brings you back to this same orbital base.",
        "board_surface" => "Boarding requires the authorized passenger transfer service."
      }
    }
  ]

  @surface_contacts [
    %{
      id: "return_shuttle",
      room_id: "earth_surface",
      name: "Earth Shuttle Attendant",
      role: "Orbital Transportation",
      x: 0.0,
      z: 0.0,
      color: 0x58A8CE,
      greeting:
        "Welcome to Earth. Your spacecraft is safely berthed in orbit. Return here when you are ready to leave.",
      topics: [%{id: "return_orbit", label: "Return to Earth Forward Base (free)"}],
      responses: %{
        "return_orbit" => "Returning requires the authorized passenger transfer service."
      }
    }
  ]

  @gateway_crew [
    %{
      id: "yard_supervisor",
      name: "Yard Supervisor",
      role: "Recovery Yard",
      color: 0xF48B32,
      greeting: "Welcome to the Freight Depot. We build our own kit here. Need the parts list?",
      topics: [%{id: "parts", label: "What do I need for both tools?"}],
      responses: %{
        "parts" =>
          "Find 6 scrap metal, 3 polymer scrap, 3 copper wire and 2 salvaged energy cells along the eastern perimeter. Gather 4 plant fibre on grass outside town. Craft Basic Polymer twice, then the pack and cutter."
      }
    },
    %{
      id: "anika_rao",
      name: "Anika Rao",
      role: "Research Engineer",
      color: 0x32CC93,
      greeting: "Anika Rao, engineering. A cutter is only as good as the pack feeding it.",
      topics: [%{id: "power", label: "How do I power the cutter?"}],
      responses: %{
        "power" =>
          "Equip the Basic Power Pack and put the Basic Cutter in Primary or Secondary. Select that hand. Press R here to recharge. Each complete cut uses 6,000 J."
      }
    },
    %{
      id: "elias_mercer",
      name: "Elias Mercer",
      role: "Freight Inspector",
      color: 0xAA83F7,
      greeting: "Mercer, freight inspection. I can check the extraction log without taking your cargo.",
      topics: [%{id: "deposits", label: "Which deposits count?"}],
      responses: %{
        "deposits" =>
          "Look beyond the settlement for a full granite or iron deposit. Get within four metres and hold the cutter steady for three seconds. Loose stones are hand salvage."
      }
    }
  ]

  @rosters %{
    "sol:starbase:green" => @green_contacts,
    "sol:base:mercury" => @mercury_contacts,
    "sol:base:earth" => @earth_contacts
  }

  @doc "Every station that has a conversational roster, in a stable order."
  def stations, do: @rosters |> Map.keys() |> Enum.sort()

  @doc "Stable lightweight roster replicated once with the world snapshot."
  def public(station_id) do
    Enum.map(roster(station_id), fn entry ->
      entry
      |> Map.take([:id, :room_id, :name, :role, :x, :z, :color, :ground_y, :talk_radius])
      |> Map.put(:station_id, station_id)
    end)
  end

  @doc "Validate room, distance and topic, then return scripted dialogue."
  def talk(station_id, pose, ship, attendant_id, topic)
      when is_binary(station_id) and is_binary(attendant_id) and is_binary(topic) do
    case Enum.find(roster(station_id), &(&1.id == attendant_id)) do
      nil ->
        {:error, :unknown_station_attendant}

      attendant ->
        case talk_to(attendant, pose, ship, topic) do
          {:ok, reply} -> {:ok, Map.put(reply, :station_id, station_id)}
          error -> error
        end
    end
  end

  def talk(_station_id, _pose, _ship, _attendant_id, _topic),
    do: {:error, :invalid_station_dialogue}

  defp roster("sol:surface:earth:arrival_site") do
    posts = Map.get(Core.World.CompiledSurface.current() || %{}, :gateway_posts, %{})

    [shuttle] = @surface_contacts
    transit = Map.merge(shuttle, Map.get(posts, shuttle.id, %{}))

    crew =
      for npc <- @gateway_crew, post = posts[npc.id] do
        npc |> Map.merge(post) |> Map.put(:room_id, "earth_surface")
      end

    [transit | crew]
  end

  defp roster(station_id) when is_binary(station_id),
    do: Map.get(@rosters, station_id, [])

  defp roster(_station_id), do: []

  defp talk_to(attendant, %{room_id: room_id, x: x, z: z}, ship, topic)
       when is_number(x) and is_number(z) do
    radius = Map.get(attendant, :talk_radius, @interaction_radius)
    dist2 = :math.pow(x - attendant.x, 2) + :math.pow(z - attendant.z, 2)

    cond do
      room_id != attendant.room_id or dist2 > radius * radius ->
        {:error, :station_attendant_out_of_range}

      topic != "greeting" and not Enum.any?(attendant.topics, &(&1.id == topic)) ->
        {:error, :invalid_station_topic}

      true ->
        message =
          case {attendant.id, topic} do
            {_, "greeting"} ->
              attendant.greeting

            {"repair", "condition"} ->
              "Your docked ship reports hull #{ship.hull}/#{ship.max_hull} and shields #{ship.shields}/#{ship.max_shields}. This is a live inspection; no repairs have been performed."

            _ ->
              Map.fetch!(attendant.responses, topic)
          end

        {:ok,
         %{
           attendant_id: attendant.id,
           name: attendant.name,
           role: attendant.role,
           room_id: attendant.room_id,
           message: message,
           topics: attendant.topics
         }}
    end
  end

  defp talk_to(_attendant, _pose, _ship, _topic),
    do: {:error, :station_attendant_out_of_range}
end
