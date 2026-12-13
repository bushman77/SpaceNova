// Station identity is server-owned. The client only maps a canonical station
// identifier to display text; it never infers which station a pilot is at
// from a position, a map identifier or a planet.
export const STATION_NAMES = {
  "sol:starbase:green": "Green Starbase",
  "sol:base:mercury": "Mercurial Forward Base",
  "sol:base:earth": "Earth Forward Base",
  "sol:surface:earth:arrival_site": "Earth Surface · Arrival Site",
}

const FORWARD_BASE = /^sol:base:[a-z0-9_-]+$/

export function stationName(stationId) {
  if (typeof stationId !== "string") return null
  return STATION_NAMES[stationId] || null
}

// Upper-case banner text for HUD lines. A forward base with no pilot-facing
// name of its own is still an orbital refinery, which is what the cockpit
// called every one of them before any of them were dockable.
export function stationBanner(stationId) {
  const name = stationName(stationId)
  if (name) return name.toUpperCase()
  return FORWARD_BASE.test(stationId || "") ? "REFINERY" : null
}

export function stationLaunchLabel(stationId) {
  if (stationId === "sol:surface:earth:arrival_site") return "Ship berthed in orbit"
  const name = stationName(stationId)
  return name ? "Launch from " + name : "Launch from station"
}

// The station this pilot is moored at, read only from the server's own
// parked-avatar roster and only from this pilot's own entry.
export function ownStationId(snapshot, pilotId) {
  const avatars = snapshot?.station_avatars
  if (!Array.isArray(avatars) || pilotId == null) return null
  const own = avatars.find(
    avatar => avatar && String(avatar.player_id) === String(pilotId))
  return typeof own?.station_id === "string" ? own.station_id : null
}

// Defence in depth for the interior roster: the server already scopes
// station presence by station, so a foreign entry here means a stale or
// mixed payload and is dropped rather than drawn in the wrong station.
export function pilotsAtStation(avatars, stationId) {
  if (!Array.isArray(avatars)) return []
  if (typeof stationId !== "string") return []
  return avatars.filter(avatar => avatar &&
    (avatar.station_id === undefined || avatar.station_id === stationId))
}

// What a pilot should do once the berth is secure. Green Starbase opens onto
// a staffed concourse; a forward base reuses that geometry for now but its
// service rooms are empty, so sending a pilot down there would mislead them.
export function stationArrivalGuidance(stationId) {
  if (stationId === "sol:starbase:green") {
    return "Your ship is secure. Walk to the small illuminated door at the " +
      "back of the hangar to enter the station."
  }
  if (stationId === "sol:base:earth") {
    return "Your ship is secure. Visit the Earth Transit Desk in the hangar " +
      "with E and choose Board shuttle to Earth (free)."
  }
  if (stationId === "sol:surface:earth:arrival_site") {
    return "You are on Earth. Your ship remains in orbit. Return to the shuttle attendant and press E to travel back."
  }
  if (stationName(stationId)) {
    return "Your ship is secure. The hangar is open to walk, and station " +
      "personnel posted here can be spoken to with E."
  }
  return "Your ship is secure."
}
