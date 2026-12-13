import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"

const client = readFileSync(new URL("./client.js", import.meta.url), "utf8")
const markup = readFileSync(new URL(
  "../../../lib/spacenova_web/controllers/game_html/show.html.heex", import.meta.url),
"utf8")

test("single ship icon toggles authoritative cruise and Newtonian", () => {
  assert.match(markup, /id="flight-mode-toggle" class="flight-mode-toggle"/)
  assert.match(markup, /id="flight-mode-toggle-button"\s+data-flight-mode-toggle/)
  assert.doesNotMatch(markup, /id="flight-mode-cruise"|id="flight-mode-newtonian"/)
  assert.match(client, /this\.flightControls\.setMode\(mode === "cruise" \? "newtonian" : "cruise"\)/)
  assert.match(client, /syncFlightModeButtons\(mode = this\.entities\.get\(this\.selfId\)\?\.flightMode\)/)
  assert.match(client, /button\.setAttribute\("aria-pressed"/)
})

test("keyboard and mouse share a single authoritative flight gate", () => {
  assert.match(client, /active: \(\) => this\.flightInputState\(\) === "ready"/)
  assert.match(client, /flightInputState\(\) \{[\s\S]*?sectorJoined:/)
})

test("Atlas and cockpit share a persistent live-adjustable 0.4x to 10x mouse sensitivity", () => {
  assert.match(client, /"#nav-mouse-sensitivity", "#cockpit-mouse-sensitivity"/)
  assert.match(client, /"#nav-mouse-steering", "#cockpit-mouse-steering"/)
  assert.match(client, /localStorage\.setItem\(this\.mouseSensitivityKey, String\(sensitivity\)\)/)
  assert.match(markup, /id="cockpit-mouse-sensitivity"\s+type="range"\s+min="40"\s+max="1000"/)
  assert.match(markup, /id="nav-mouse-sensitivity"\s+type="range"\s+min="40"\s+max="1000"/)
})

test("native fallback mouse impulses must stop even without pointer lock", () => {
  assert.match(client, /document\.pointerLockElement !== this\.canvas && !this\.mouseFallback/)
  assert.match(client, /document\.pointerLockElement === this\.canvas \|\| this\.mouseFallback/)
})

test("cockpit shows an explicit manual helm takeover instead of silently altering cruise", () => {
  assert.match(markup, /id="cockpit-flight-input-status"/)
  assert.match(markup, /id="cockpit-take-helm"/)
  assert.match(client, /this\.solarEnterFreeFlight\(\(ok, navigation, reason\) =>/)
})

test("laser hold during cruise transfers manual helm before firing in the new region", () => {
  assert.match(client, /const takeover = input === "cruise" && this\.inSystemCruise\(\)/)
  assert.match(client, /this\.laserTakeoverPending = true[\s\S]*?this\.solarEnterFreeFlight\(/)
  // Both manual input sources must pass the same authoritative flight gate.
  assert.match(client, /if \(\(this\.manualLaserPointerHeld \|\| this\.nativeFlightGamepad\?\.isFiring\(\)\) &&\s*!this\.shipWalkPose && this\.flightInputState\(\) === "ready"\) \{/)

  assert.match(client, /regionTransferring: Boolean\(navigation\?\.free_flight\)/)
  assert.match(client, /this\.spaceLaser\?\.resetForWorld\(\)/)
})

test("own-ship movement previews do not reset authoritative camera prediction", () => {
  assert.match(client, /const ownShip = id === this\.selfId \? this\.entities\.get\(id\) : null/)
  assert.match(client, /applyOwnShipMovementPreview\(ownShip, entity\)/)
  assert.match(client, /if \(ownShip\) \{[\s\S]*?\} else \{\s*this\.upsertEntity\(entity\)/)
})
