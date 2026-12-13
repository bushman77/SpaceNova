// Visual selection only. Neither an HMD nor a desktop client may request
// docking by declaring this state: MapServer owns docked_pilots and it owns
// which station a berth belongs to.
//
// The berth's station comes from the server, so this never carries a list of
// dockable stations of its own. Snapshots written before station identity
// existed report no station and can only be Green Starbase, which is why the
// private free-flight region remains an accepted fallback.
const FREE_FLIGHT_REGION = /^sol:free_[1-9][0-9]*$/

export function stationInteriorVisible({docked, mapId, dockedStationId} = {}) {
  if (docked !== true) return false
  if (typeof dockedStationId === "string" && dockedStationId.length > 0) return true
  return typeof mapId === "string" && FREE_FLIGHT_REGION.test(mapId)
}

// Map ID, berth state and the berth's station arrive together in the
// authenticated world snapshot.
export function pilotBerthedInWorld(map, ownId) {
  if (ownId == null || !Array.isArray(map?.docked_pilots)) return false
  if (!map.docked_pilots.some(id => String(id) === String(ownId))) return false

  const own = map.station_avatars?.find(
    avatar => avatar && String(avatar.player_id) === String(ownId))
  if (typeof own?.station_id === "string" && own.station_id.length > 0) return true

  return typeof map.map_id === "string" && FREE_FLIGHT_REGION.test(map.map_id)
}
