defmodule Core.Universe.StoryTraffic do
  @moduledoc """
  Private story vessels for the "First Run" prologue (docs/story-first-run.md).

  A story vessel is staged by the server for exactly one pilot. It never
  enters the shared `Core.Universe.Traffic` map, so other pilots cannot see,
  hail, attack or seize it, and the live game's procedural raider settings
  are untouched. Navigation keeps these vessels in a per-pilot overlay and
  merges them into that pilot's sensor, hail and tactical views only.

  Story vessels hold position at the point where they were staged. They are
  short-lived scene props for one encounter hold, not scheduled traffic.

  Clients never name, position or choose a script. The story layer in the
  `spacenova` app asks Navigation to stage one after a server-confirmed step.
  """

  alias Core.Factions
  alias Core.NPC.Catalog, as: NPCCatalog
  alias Core.Universe.GreenStarbase

  @intercepts [:leaked_routes_intercept, :following_money_intercept]
  @scripts [:vesper_pass, :corsair_raid] ++ @intercepts

  @type script :: :vesper_pass | :corsair_raid | :leaked_routes_intercept | :following_money_intercept

  @doc "Private intercept scripts share once-per-voyage staging rules."
  def intercept?(script), do: script in @intercepts

  @spec scripts() :: [script()]
  def scripts, do: @scripts

  @doc "The private contact ID of a script for one pilot."
  @spec contact_id(pos_integer(), script()) :: String.t()
  def contact_id(player_id, :vesper_pass),
    do: "traffic:sol:story:#{player_id}:vesper-02"

  def contact_id(player_id, :corsair_raid),
    do: "traffic:sol:story:#{player_id}:corsair-17"

  def contact_id(player_id, :leaked_routes_intercept),
    do: "traffic:sol:story:#{player_id}:breaker-09"

  def contact_id(player_id, :following_money_intercept),
    do: "traffic:sol:story:#{player_id}:cinder-04"

  # Retain the original Breaker-09 API and wire identity.
  def intercept_id(player_id, voyage),
    do: intercept_id(player_id, :leaked_routes_intercept, voyage)

  def intercept_id(player_id, script, voyage) when script in @intercepts,
    do: "flyby:" <> contact_id(player_id, script) <> ":" <> Integer.to_string(voyage)

  @doc "Authoritative route eligibility; supports internal and public navigation snapshots."
  def intercept_route?(%{
        system_id: "sol",
        status: :traveling,
        origin_id: "venus",
        destination_id: "earth",
        free_flight: false,
        logout_paused: false,
        pending_encounter: nil,
        tactical_encounter: nil,
        travel_distance_km: distance,
        distance_travelled_km: travelled
      })
      when distance > 0 and travelled >= distance * 0.12,
      do: true

  def intercept_route?(_), do: false

  @doc "Script-specific route validation against authoritative navigation geometry."
  def intercept_route?(:leaked_routes_intercept, voyage), do: intercept_route?(voyage)

  # Green Starbase is charted as a free waypoint, not a named planet. Require
  # the server-resolved canonical destination, not just any deep-space route.
  # Allow one game km for floating-point serialization of the chart position.
  def intercept_route?(:following_money_intercept, %{
        system_id: "sol",
        status: :traveling,
        origin_id: "mercury",
        destination_id: nil,
        destination_position_km: %{x: x, y: y, z: z},
        free_flight: false,
        logout_paused: false,
        pending_encounter: nil,
        tactical_encounter: nil,
        travel_distance_km: distance,
        distance_travelled_km: travelled
      })
      when is_number(x) and is_number(y) and is_number(z) and
             distance > 0 and travelled >= distance * 0.12 do
    center = GreenStarbase.position_km()
    dx = x - center.x
    dy = y - center.y
    dz = z - center.z
    dx * dx + dy * dy + dz * dz <= 1.0
  end

  def intercept_route?(_, _), do: false

  @doc "Which script a contact or encounter ID belongs to, if any."
  @spec script_of(term()) :: script() | nil
  def script_of(id) when is_binary(id) do
    cond do
      not String.contains?(id, "traffic:sol:story:") -> nil
      String.contains?(id, ":vesper-02") -> :vesper_pass
      String.contains?(id, ":corsair-17") -> :corsair_raid
      String.contains?(id, ":breaker-09") -> :leaked_routes_intercept
      String.contains?(id, ":cinder-04") -> :following_money_intercept
      true -> nil
    end
  end

  def script_of(_id), do: nil

  @doc "True for any private story contact or encounter ID."
  @spec story_id?(term()) :: boolean()
  def story_id?(id), do: script_of(id) != nil

  @doc """
  Build the private vessel for `script`, offset from the pilot's current SOL
  position so it lies inside the close-pass radius. `voyage_number` is the
  pilot's voyage number, so a redo on a later voyage is a new encounter.
  """
  @spec build(pos_integer(), script(), map(), pos_integer()) :: map()
  def build(player_id, script, position_km, voyage_number)
      when script in @scripts and is_map(position_km) and
             is_integer(voyage_number) and voyage_number > 0 do
    spec = spec(script)
    ship_class = spec.ship_class

    %{
      id: contact_id(player_id, script),
      story_script: script,
      story_player_id: player_id,
      call_sign: spec.call_sign,
      kind: spec.kind,
      ship_class: ship_class,
      faction_id: spec.faction_id,
      disposition: spec.disposition,
      purpose: spec.purpose,
      state: :in_transit,
      origin_id: spec.origin_id,
      destination_id: spec.destination_id,
      location_id: nil,
      cargo: spec.cargo,
      combat: initial_condition(ship_class),
      settled_encounters: MapSet.new(),
      voyage_number: voyage_number,
      # A raider pinning Vesper-02 is attackable; Varga's courier is not.
      protected?: spec.protected?,
      surrender_at: spec.surrender_at,
      message: spec.message,
      position_km: %{
        x: position_km.x + spec.offset_km.x,
        y: position_km.y + spec.offset_km.y,
        z: position_km.z + spec.offset_km.z
      }
    }
  end

  @doc "Comms reply for a story vessel; replaces the generic traffic hail."
  @spec hail_response(map()) :: map()
  def hail_response(vessel) do
    %{
      id: vessel.id,
      call_sign: vessel.call_sign,
      ship_class: vessel.ship_class,
      faction_id: vessel.faction_id,
      faction_name: Factions.name(vessel.faction_id) || "Unregistered Organization",
      disposition: vessel.disposition,
      origin_id: vessel.origin_id,
      destination_id: vessel.destination_id,
      purpose: vessel.purpose,
      state: vessel.state,
      cargo: vessel.cargo,
      message: vessel.message,
      transcript: hail_transcript(Map.get(vessel, :story_script), vessel.message)
    }
  end

  @doc "Distance from a SOL position to the Green Starbase, in game km."
  @spec starbase_distance_km(map()) :: float()
  def starbase_distance_km(position) when is_map(position) do
    center = GreenStarbase.position_km()

    :math.sqrt(
      :math.pow(position.x - center.x, 2) +
        :math.pow(position.y - center.y, 2) +
        :math.pow(position.z - center.z, 2)
    )
  end

  # Scripted comms are read-only and tied to the contact's server-owned
  # story identity; they never constitute a mission offer or tactical result.
  defp hail_transcript(:vesper_pass, greeting),
    do: [
      %{speaker: "Captain Ines Varga", channel: "Vesper-02", text: greeting},
      %{
        speaker: "Captain Ines Varga",
        channel: "Vesper-02",
        text:
          "There's been strange interference around the Green Starbase. " <>
            "Somebody knows exactly when our shipments leave. Keep a hand " <>
            "near the flight controls, rookie."
      }
    ]

  defp hail_transcript(:corsair_raid, greeting),
    do: [
      %{speaker: "Corsair-17", channel: "Unregistered raider", text: greeting},
      %{
        speaker: "Corsair-17",
        channel: "Open channel",
        text:
          "Walk away and Vesper's cargo changes hands without you getting hurt. " <>
            "Stay and you'll learn what our guns can do."
      }
    ]

  defp hail_transcript(:leaked_routes_intercept, greeting),
    do: [
      %{speaker: "Breaker-09", channel: "Open channel", text: greeting}
    ]

  defp hail_transcript(:following_money_intercept, greeting),
    do: [
      %{speaker: "Cinder-04", channel: "Open channel", text: greeting}
    ]

  defp hail_transcript(_, _), do: []

  defp spec(:vesper_pass) do
    %{
      call_sign: "Vesper-02",
      kind: :courier,
      ship_class: "scow",
      faction_id: "helios_couriers",
      disposition: :neutral,
      purpose: :express_delivery,
      origin_id: "earth",
      destination_id: "mars",
      cargo: %{"medical_supplies" => 48, "civilian_mail" => 120},
      protected?: true,
      surrender_at: nil,
      offset_km: %{x: 180_000.0, y: -120_000.0, z: 25_000.0},
      message:
        "Vesper-02, Captain Ines Varga, Helios Couriers. Welcome to the lane, " <>
          "rookie. Same run as you, Earth to Mars. Keep your eyes open past the " <>
          "starbase; somebody has been picking at our couriers out there."
    }
  end

  defp spec(:corsair_raid) do
    %{
      call_sign: "Corsair-17",
      kind: :raider,
      ship_class: "dart",
      faction_id: "independent_raiders",
      disposition: :hostile,
      purpose: :intercept_traffic,
      origin_id: "deep_space",
      destination_id: "mars",
      # Stolen from Vesper-02; seized as real cargo on surrender.
      cargo: %{"civilian_mail" => 40},
      protected?: false,
      # Tuned to be beatable: it gives up at half hull.
      surrender_at: 0.5,
      offset_km: %{x: -140_000.0, y: 160_000.0, z: -20_000.0},
      message:
        "Corsair-17. This isn't your fight, courier. Turn around and keep " <>
          "your little SpaceNova in one piece."
    }
  end

  defp spec(:leaked_routes_intercept) do
    %{
      call_sign: "Breaker-09",
      kind: :raider,
      ship_class: "dart",
      faction_id: "independent_raiders",
      disposition: :hostile,
      purpose: :intercept_traffic,
      origin_id: "deep_space",
      destination_id: "earth",
      cargo: %{},
      protected?: false,
      surrender_at: 0.5,
      offset_km: %{x: -140_000.0, y: 160_000.0, z: -20_000.0},
      message:
        "The exchange record. That's all we want. Hand it over and you can continue on your way."
    }
  end

  defp spec(:following_money_intercept) do
    %{
      call_sign: "Cinder-04",
      kind: :raider,
      ship_class: "dart",
      faction_id: "independent_raiders",
      disposition: :hostile,
      purpose: :intercept_traffic,
      origin_id: "deep_space",
      destination_id: GreenStarbase.id(),
      cargo: %{},
      protected?: false,
      surrender_at: 0.5,
      offset_km: %{x: -140_000.0, y: 160_000.0, z: -20_000.0},
      message:
        "Mercury traffic, you are carrying a standards review that does not concern you. Dump it and continue."
    }
  end

  defp initial_condition(ship_class) do
    definition = NPCCatalog.fetch!(ship_class)

    %{
      hull: definition.max_hull,
      max_hull: definition.max_hull,
      shields: definition.max_shields,
      max_shields: definition.max_shields,
      status: :alive
    }
  end
end
