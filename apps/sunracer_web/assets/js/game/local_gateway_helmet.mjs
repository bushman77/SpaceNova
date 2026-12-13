import {HelmetClient} from "./helmet_client.mjs"
import {gatewayPresentation} from "./local_gateway_presentation.mjs"
import {localVisualPose} from "./local_visual_pose.mjs"
import {projectGatewayNavigation} from "./helmet_planetary_navigation.mjs"
import {GatewayCombatReceiver} from "./gateway_combat_effects.mjs"
import {projectStationDialogue} from "./station_dialogue_view.mjs"

// Reuse the existing presentation, never its Phoenix connection.
export class LocalGatewayHelmet extends HelmetClient {
  constructor(root) {
    super(root)
    this.credential = null
    this.gatewayDiagnostics = true
    this.gatewayCombat = new GatewayCombatReceiver()
    this.lastFrameReceivedAt = -Infinity
    this.watchdog = null
    this.sessionEnded = false
  }
  startLocal() {
    this.setupImmersiveControls()
    this.message("Paired. Tap ENTER VR, rotate to landscape, then enter cockpit on the desktop.")
    window.addEventListener("resize", () => {
      this.resize()
      if (this.mode === "combat" && this.immersiveReady && !this.running) this.startRendering()
    })
    window.addEventListener("orientationchange", () => {
      this.headTracking.requestRecenter()
      this.resize()
    })
    document.addEventListener("visibilitychange", () => {
      this.screenWake.onVisibilityChange()
      if (document.hidden) {
        this.running = false
        this.cancelFrame()
      } else if (this.mode === "combat" && this.immersiveReady) this.startRendering()
    })
    window.addEventListener("pagehide", () => this.endLocal("Scan a new QR."), {once:true})
    this.watchdog = setInterval(() => {
      if (this.mode === "combat" && performance.now() - this.lastFrameReceivedAt > 5000) {
        this.setMode("standby")
        this.message("Waiting for fresh desktop telemetry.")
      }
    }, 1000)
  }
  acceptGatewayFrame({map, view}) {
    if (this.sessionEnded) return
    this.lastFrameReceivedAt = performance.now()
    const {kind, self} = gatewayPresentation(map, view)
    this.stationDialogueView = kind === "station" ? projectStationDialogue(view?.station_dialogue) : null
    if (kind !== "flight" && kind !== "station") {
      this.gatewayCombat.clear()
      this.beams = []
      this.lastLaserFeedback = null
      if (this.mode === "combat") this.setMode("standby")
      this.message(kind === "standby" ? "Waiting for desktop cockpit mode." :
        kind === "waiting_station" ? "Waiting for station avatar telemetry." :
        "Waiting for own-ship telemetry. Sector: " + map.map_id +
          " · Entities: " + map.entities.length)
      return kind
    }
    const snap = this.mode !== "combat" || this.selfId !== self ||
      this.mapId !== map.map_id || this.docked !== (kind === "station")
    this.selfId = self
    if (snap) {
      this.entities.clear()
      this.gatewayCombat.clear()
    }
    this.mode = "combat"
    this.localRelayActive = true
    // Replace on every frame: departures and absent metadata clear old scenery.
    this.navComputer.solarNavigation = projectGatewayNavigation(view?.navigation)
    this.applyWorld(map, {snap})
    const effects = this.gatewayCombat.apply(kind === "flight" ? view?.combat_effects : null,
      map.map_id, performance.now())
    this.beams = effects.beams
    this.lastLaserFeedback = effects.feedback
    this.localVisualPose = kind === "flight" ? localVisualPose(map, self, performance.now()) : null
    if (this.immersiveReady && !this.running) this.startRendering()
    return kind
  }
  // Read-only flight: no server-side gaze actions.
  updateHelmetGaze(target, time) {
    const update = this.gaze.update(target === "recenter" ? target : null, time,
      this.running && this.immersiveReady && this.headTracking.ready(time))
    this.view?.updateGazeFeedback(update)
    if (update.activated === "recenter" && this.headTracking.recenter()) this.gaze.reset()
  }
  updateModeIcon() { this.view?.setHelmetModeIcon({visible:false}) }
  updateSurrenderChoice() { this.view?.setHelmetSurrenderChoice({open:false}) }
  updateRespawnPanel() { this.view?.setHelmetDestroyed({destroyed:false}) }
  showWaitingForCockpit() { this.message("Waiting for desktop cockpit mode.") }
  report() {}
  persistCalibration() {}
  endLocal(message) {
    this.sessionEnded = true
    clearInterval(this.watchdog)
    this.watchdog = null
    this.setMode("standby")
    this.headTracking.stop()
    this.screenWake.disable()
    this.message(message)
  }
}
