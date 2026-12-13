// Package the actual phone client and its renderer dependencies. Do not
// initialize a pilot session or connect to Phoenix in this diagnostic.
// Receive only the desktop's read-only visual projection over the local LAN.
import {HelmetClient} from "./game/helmet_client.mjs"
import {LocalGatewayHelmet} from "./game/local_gateway_helmet.mjs"

// Remove the secret before any asynchronous operation. Keep the resulting
// session in this document's memory only; refresh requires a new invitation.
const invitation = location.hash.slice(1)
if (location.hash) history.replaceState(null, "", "/helmet")
const secure = window.isSecureContext && location.protocol === "https:"
let webgl = false
try {
  const context = document.createElement("canvas").getContext("webgl2")
  webgl = Boolean(context)
  context?.getExtension("WEBGL_lose_context")?.loseContext()
} catch {}
const renderer = typeof HelmetClient === "function" && typeof HelmetClient.prototype.start === "function"
for (const [id, name, passed] of [
  ["secure", "HTTPS secure context", secure],
  ["webgl", "WebGL2", webgl],
  ["renderer", "Headset renderer bundle", renderer],
]) {
  document.getElementById(id).textContent = name + ": " + (passed ? "PASS" : "FAIL")
}
const result = document.getElementById("result")
const paired = document.getElementById("pairing")
const tokenPattern = /^[a-f0-9]{48}$/
async function authenticateLocalPhone() {
  if (!secure || !webgl || !renderer) {
    result.textContent = "LOCAL GATEWAY TEST FAILED — check the items above."
    return
  }
  if (!tokenPattern.test(invitation)) {
    paired.textContent = "Local pairing: scan a fresh one-time laptop QR."
    result.textContent = "LOCAL GATEWAY READY — no authenticated session."
    return
  }
  try {
    const request = (path, method, token) => fetch(path, {
      method, headers: {Authorization: "Bearer " + token},
      credentials: "omit", cache: "no-store", referrerPolicy: "no-referrer",
      redirect: "error",
    })
    const response = await request("/helmet/pair", "POST", invitation)
    if (!response.ok) throw new Error("Pairing rejected")
    const {session} = await response.json()
    if (!tokenPattern.test(session || "")) throw new Error("Invalid session")
    const proof = await request("/helmet/session", "GET", session)
    if (!proof.ok || (await proof.json()).paired !== true) throw new Error("Session rejected")
    paired.textContent = "Local pairing: PASS"
    result.textContent = "LOCAL HEADSET PAIRED — waiting for live LAN telemetry."
    const headset = new LocalGatewayHelmet(document.getElementById("helmet-client"))
    headset.startLocal()
    document.getElementById("helmet-fullscreen").disabled = false
    // Explicit gesture is not necessary for read-only telemetry; full SBS
    // rendering and sensor activation remain a later stage.
    await receiveWorld(request, session, headset)
  } catch {
    paired.textContent = "Local pairing: FAIL — scan a new QR."
    result.textContent = "Invitation expired, already used or rejected."
  }
}
async function receiveWorld(request, session, headset) {
  const status = document.getElementById("telemetry")
  let since = 0, frames = 0
  try {
    while (true) {
      const response = await request("/helmet/world?since=" + since, "GET", session)
      if (response.status === 204) {
        status.textContent = frames ? "LAN telemetry: idle — " + frames + " frames received" : "LAN telemetry: waiting for world state"
        continue
      }
      if (!response.ok) throw new Error("World stream unavailable")
      const frame = await response.json()
      if (!Number.isSafeInteger(frame.seq) || frame.seq <= since ||
          !Number.isSafeInteger(frame.map?.tick) || typeof frame.map?.map_id !== "string" ||
          !Array.isArray(frame.map?.entities)) throw new Error("Invalid world frame")
      since = frame.seq
      frames++
      status.textContent = "LAN telemetry: PASS — " + frames + " frames"
      document.getElementById("world").textContent =
        "Sector: " + frame.map.map_id + " · Tick: " + frame.map.tick + " · Entities: " + frame.map.entities.length +
        " · Planet: " + (frame.view?.navigation?.planetary_view?.body_id || "none")
      const presentation = headset.acceptGatewayFrame(frame)
      result.textContent = "LOCAL WORLD STREAM ACTIVE — " + (presentation || "standby")
    }
  } catch {
    status.textContent = "LAN telemetry: disconnected — scan a fresh QR to reconnect."
    result.textContent = "Local session ended. Scan a fresh QR."
    headset.endLocal("Local link ended. Scan a fresh QR.")
  }
}

void authenticateLocalPhone()
