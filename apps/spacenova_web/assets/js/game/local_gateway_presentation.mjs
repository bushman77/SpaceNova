import {pilotBerthedInWorld} from "./green_starbase_interior_state.mjs"

// Read only the authenticated desktop's identity and authoritative roster.
// Never substitute another pilot's ship or invent a docked camera pose.
export function gatewayPresentation(map, view) {
  const self = view?.self_id == null ? null : String(view.self_id)
  if (view?.mode !== "combat" || self == null) return {kind:"standby", self}
  const avatar = map?.station_avatars?.find(a => a && String(a.player_id) === self)
  const berthed = map?.docked_pilots?.some(id => String(id) === self)
  if (berthed) {
    if (pilotBerthedInWorld(map, self) && avatar &&
        [avatar.x, avatar.z, avatar.yaw].every(Number.isFinite)) return {kind:"station", self}
    return {kind:"waiting_station", self}
  }
  const own = map?.entities?.find(e => e && String(e.id) === self)
  return {kind:own ? "flight" : "waiting_ship", self}
}
