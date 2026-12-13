import {stationBanner} from "./station_identity.mjs"

// Station safety data comes from authoritative orbital positions, not the
// projected refinery mesh. The client never estimates a collision boundary.
export function ownStationWarning(snapshot, pilotId) {
  const warnings = snapshot?.station_warnings
  if (!Array.isArray(warnings) || pilotId == null) return null
  return warnings.find(warning =>
    warning && String(warning.entity_id) === String(pilotId)
  ) || null
}

export function stationWarningView(warning) {
  if (!warning || typeof warning.station_id !== "string") return null
  if (warning.station_id === "sol:starbase:green") {
    if (!["caution", "critical", "approach"].includes(warning.level) ||
        !Number.isFinite(warning.distance_km) || warning.distance_km < 0) return null
    const approach = warning.level === "approach"
    const critical = warning.level === "critical"
    return {
      level: warning.level,
      label: approach ? "GREEN STARBASE · OPEN BAY APPROACH" :
        critical ? "CRITICAL · GREEN STARBASE HULL" :
          "CAUTION · GREEN STARBASE PROXIMITY",
      detail: Math.round(warning.distance_km).toLocaleString("en-US") +
        " KM FROM STARBASE CENTER · DOCKING UNAVAILABLE",
      announcement: approach ? "Green Starbase approach corridor ahead. Docking is not yet active." :
        critical ? "Critical: Green Starbase hull nearby. Brake or change course." :
          "Caution: Green Starbase proximity.",
    }
  }
  if (!["caution", "critical"].includes(warning.level) ||
      !Number.isFinite(warning.clearance_km) || warning.clearance_km < 0 ||
      !/^sol:base:[a-z0-9_-]+$/.test(warning.station_id)) return null

  const critical = warning.level === "critical"
  // The hull is a protected solid at every forward base, dockable or not.
  // Where the server reports berths open, say so without implying this
  // pilot is cleared: the stop, not the proximity, is what docks a ship.
  const dockable = warning.docking_available === true
  const name = stationBanner(warning.station_id) || "REFINERY"
  return {
    level: warning.level,
    label: critical ? "CRITICAL · " + name + " COLLISION RISK"
      : "CAUTION · " + name + " APPROACH",
    detail: Math.round(warning.clearance_km).toLocaleString("en-US") +
      " KM TO STATION HULL · " +
      (dockable ? "BERTHS OPEN · STOP AT THE HULL TO DOCK" : "NO DOCKING CLEARANCE"),
    announcement: critical
      ? "Critical: station hull ahead. Brake or change course."
      : dockable
        ? "Caution: approaching a forward base. Come to a stop at the hull to dock."
        : "Caution: approaching an orbital refinery.",
  }
}
