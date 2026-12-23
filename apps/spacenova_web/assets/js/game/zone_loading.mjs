import {compiledSurfaceId} from "./compiled_surface_state.mjs"
import {stationName} from "./station_identity.mjs"

const EARTH = "sol:surface:earth:arrival_site"

export function destinationName(mapId, stationId, regionName) {
  if (stationId === EARTH) return "Continental Gateway"
  if (stationId) return stationName(stationId) || "Station interior"
  if (mapId?.startsWith("sol:free_")) return "Deep space"
  if (regionName) return regionName
  if (!mapId || mapId === "1-1") return "Locating pilot"
  return mapId.split(":").at(-1).replaceAll("_", " ").replace(/\b\w/g, c => c.toUpperCase()) + " orbit"
}

// Both the unbundled native login and the game bundle use the same instance.
// Keep the overlay outside the inert game root, including its recovery actions.
export function zoneLoading(root) {
  return root.zoneLoading ??= new ZoneLoading(root)
}

export class ZoneLoading {
  constructor(root) {
    const doc = root.ownerDocument
    this.root = root
    this.panel = doc.querySelector("#zone-loading")
    this.caption = doc.querySelector("#zone-caption")
    this.destination = doc.querySelector("#zone-destination")
    this.activity = doc.querySelector("#zone-activity")
    this.recovery = doc.querySelector("#zone-recovery")
    this.phase = "idle"
    this.win = doc.defaultView
    const launcher = doc.querySelector("#zone-launcher")
    launcher.hidden = root.dataset.nativeClient !== "true"
    launcher.addEventListener("click", () => this.win.location.replace("./index.html"))
    doc.querySelector("#zone-retry").addEventListener("click", () => this.win.location.reload())
    // Window-level game hotkeys would otherwise still fire through an inert root.
    this.win.addEventListener("keydown", event => {
      if (this.active && !event.ctrlKey && !event.metaKey && !event.altKey) {
        event.stopImmediatePropagation()
      }
    }, true)
  }

  get active() { return this.phase !== "idle" }

  show(phase, destination, message) {
    const entering = !this.active
    if (entering || this.phase === "error") {
      this.started = this.win.performance.now()
      this.recovery.hidden = true
      this.win.clearTimeout(this.timer)
      this.timer = this.win.setTimeout(() => { this.recovery.hidden = false }, 20000)
      this.panel.hidden = false
      this.root.inert = true
      this.root.setAttribute("aria-busy", "true")
    }
    this.phase = phase
    if (entering) this.onEnter?.()
    this.panel.dataset.stage = phase
    this.caption.textContent = phase === "error" ? "Loading interrupted" : "Loading"
    this.destination.textContent = destination
    this.progress(message)
  }

  progress(message) {
    if (this.activity.textContent !== message) this.activity.textContent = message
  }

  join(mapId) {
    this.show("world", destinationName(mapId), "Joining the sector…")
  }

  scene(mapId, stationId, regionName) {
    this.show("scene", destinationName(mapId, stationId, regionName), "Preparing the scene…")
  }

  fail(message) {
    this.show("error", this.destination.textContent || "SpaceNova", message)
    this.win.clearTimeout(this.timer)
    this.recovery.hidden = false
  }

  hide() {
    this.win.clearTimeout(this.timer)
    this.phase = "idle"
    this.panel.hidden = true
    this.root.inert = false
    this.root.removeAttribute("aria-busy")
  }

  // Called after a draw, never from an asynchronous asset callback. A late
  // result from an old scene cannot finish a new join or dismiss an error.
  rendered(client, now) {
    if (this.phase !== "scene" || client.channel?.state !== "joined" || client.switchingRegion) return
    const pose = client.stationPosition
    if (client.docked && !pose) return
    if (client.dockedStationId && pose?.station_id && pose.station_id !== client.dockedStationId) return
    const id = compiledSurfaceId(pose)
    if (id) {
      const interior = client.stereoView?.hangar
      if (interior?.compiledSurfaceId !== id) return
      if (interior.compiledError) return this.fail(interior.compiledError)
      if (!interior.localCollision) {
        return this.progress(interior.compiledStatus || "Loading terrain…")
      }
      if (client.compiledPlayer?.id !== id) {
        return this.progress(client.surfaceEquipment?.status() || "Synchronizing surface equipment…")
      }
      if (client.compiledPlayer.failed) return this.fail("Could not synchronize your position.")
    }
    // Keep fast transitions legible. Slow loads disappear on the first ready frame.
    if (now - this.started >= 420) this.hide()
  }
}
