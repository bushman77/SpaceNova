import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"

const markup=readFileSync(new URL("../../../lib/spacenova_web/controllers/game_html/show.html.heex",import.meta.url),"utf8")
const css=readFileSync(new URL("../../css/app.css",import.meta.url),"utf8")

test("Solar Atlas uses one full-screen map and independent HUD overlay",()=>{
  assert.match(markup,/class="nav-shell atlas-hud-shell"/)
  assert.match(markup,/class="atlas-hud-top"/)
  assert.match(markup,/id="nav-solar-view"\s+class="solar-atlas-layout"/)
  assert.match(markup,/id="nav-flight-panel"\s+class="hud-flight-widget"/)
  assert.match(markup,/id="nav-target-panel"\s+class="solar-atlas-panel hud-target-widget"/)
  assert.doesNotMatch(markup,/class="solar-operations-panel"/)
  assert.match(css,/\.navigation-computer #nav-solar-chart \{/)
  assert.match(css,/\.navigation-computer #nav-sector-view .nav-layout \{/)
})

test("critical game, navigation and HUD controls remain unique",()=>{
  for(const id of [
    "nav-close","nav-view-system","nav-view-sector","nav-solar-chart",
    "nav-chart","nav-solar-engage","nav-solar-cancel","nav-solar-progress",
    "nav-traffic-contacts","nav-traffic-comms","nav-solar-context-menu",
    "nav-solar-context-target","nav-target-panel","nav-target-dismiss",
    "nav-hud-drag","nav-hud-reset","nav-solar-analysis","nav-system-bodies",
    "nav-helmet-open","nav-helmet-status","nav-mouse-steering",
  ]){
    const matches=markup.match(new RegExp('id="'+id+'"',"g"))??[]
    assert.equal(matches.length,1,id)
  }
  assert.match(markup,/id="nav-target-panel"[^>]*\s+hidden\s*>/s)
})

// Branding invariant: the in-game Atlas must use the current public name.
import {readFileSync as readBrandingFileSync} from "node:fs"
import {test as brandingTest} from "node:test"
import {strict as brandingAssert} from "node:assert"
brandingTest("Atlas HUD shows SpaceNova branding", () => {
  const view = readBrandingFileSync(new URL("../../../lib/spacenova_web/controllers/game_html/show.html.heex", import.meta.url), "utf8")
  brandingAssert.match(view, /SPACE<span>NOVA<\/span>/)
})

test("desktop cockpit exposes only one flight mode toggle and one visible SVG", () => {
  const client=readFileSync(new URL("./client.js",import.meta.url),"utf8")
  assert.equal((markup.match(/data-flight-mode-toggle/g) || []).length, 1)
  assert.equal((markup.match(/data-mode-icon=/g) || []).length, 2)
  assert.match(markup, /data-mode-icon="newtonian"[^>]*\s+hidden\s*>/s)
  assert.doesNotMatch(markup, /id="flight-mode-cruise"|id="flight-mode-newtonian"/)
  assert.match(client, /icon\.hidden = icon\.dataset\.modeIcon !==/)
  assert.match(client, /this\.flightControls\.setMode\(mode === "cruise" \? "newtonian" : "cruise"\)/)
})

test("Atlas reorganizes existing controls into settings and command toolbar", () => {
  assert.match(markup, /id="atlas-settings" class="atlas-settings"/)
  assert.match(markup, /class="atlas-command-toolbar"/)
  assert.match(markup, /id="atlas-connection-status"/)
  assert.match(markup, /form="pilot-logout-form"/)
  for (const id of ["nav-control-drawer","nav-inventory-open","nav-helmet-open","nav-hud-reset",
    "atlas-profile","atlas-missions","atlas-contacts-open","atlas-sensor-contacts","atlas-diagnostics-open"]) {
    assert.equal((markup.match(new RegExp('id="'+id+'"',"g"))||[]).length,1,id)
  }
  assert.match(css,/\.atlas-settings-panel,\.atlas-tool-panel/)
  assert.match(css,/background:rgb\(3 9 20 \/ 85%\)/)
  const nav=readFileSync(new URL("./navigation_computer.mjs",import.meta.url),"utf8")
  assert.match(nav,/contacts\.open = !contacts\.open/)
  assert.match(nav,/panel\.open = !panel\.open/)
  const client=readFileSync(new URL("./client.js",import.meta.url),"utf8")
  assert.match(client,/this\.text\("#atlas-connection-status", label\)/)
  assert.match(client,/this\.text\("#atlas-pilot-name", pilot\.pilot_name\)/)
})

test("docking approach has no redundant manual request panel",()=>{
  const client=readFileSync(new URL("./client.js",import.meta.url),"utf8")
  assert.doesNotMatch(markup,/id="(?:starbase-docking-prompt|starbase-dock|starbase-dock-feedback)"/)
  assert.doesNotMatch(client,/requestStarbaseDock|#starbase-docking-prompt|#starbase-dock-feedback/)
  for(const id of ["starbase-docking-countdown","starbase-docking-seconds",
    "station-proximity-warning","starbase-docked-panel","starbase-launch"]){
    assert.equal((markup.match(new RegExp('id="'+id+'"',"g"))||[]).length,1,id)
  }
  assert.match(client,/dockingSeconds\(this\.stationDockingHold, time\)/)
  assert.match(client,/stationWarningView\(warning\)/)
})

test("ship status shows only hull and shield while retaining HUD movement",()=>{
  const panel=markup.slice(markup.indexOf('id="cockpit-window-ship-status"'),markup.indexOf('id="cockpit-window-minimap"'))
  for(const id of ["hud-hp","hud-hp-bar","hud-shields","hud-shield-bar","ship-status-drag-handle"]){
    assert.equal((panel.match(new RegExp('id="'+id+'"',"g"))||[]).length,1,id)
  }
  assert.doesNotMatch(panel,/id="(?:hud-pilot|hud-ship|hud-config|hud-equipment|hud-coordinates|hud-speed|ship-status-hide|ship-status-collapse)"/)
  assert.doesNotMatch(panel,/Flight telemetry|Active pilot|<button/)
  assert.match(panel,/data-cockpit-fixed-expanded/)
  assert.match(panel,/data-cockpit-drag-handle/)
  assert.match(markup,/data-cockpit-visibility="ship_status"/)
  const client=readFileSync(new URL("./client.js",import.meta.url),"utf8")
  // Actual speed is covered by the dashboardModel behavioural tests.
  const stereo=readFileSync(new URL("./stereo_view.js",import.meta.url),"utf8")
  assert.doesNotMatch(client,/#hud-speed/)
  assert.match(stereo,/ctx\.fillText\("VEL " \+ model\.speed \+ " u\/s"/)
  assert.match(css,/\.ship-status-track \{height: \.27rem/)
})
