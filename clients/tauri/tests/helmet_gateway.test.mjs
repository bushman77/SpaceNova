import assert from "node:assert/strict"
import test from "node:test"
import {readFileSync} from "node:fs"
// Source assertions must behave identically on Windows CRLF and Unix LF checkouts.
const read = path => readFileSync(new URL(path, import.meta.url), "utf8").replace(/\r\n/g, "\n")
const gateway = read("../src-tauri/src/helmet_gateway.rs")
const entry = read("../../../apps/spacenova_web/assets/js/helmet_gateway.js")
const control = read("../../../apps/spacenova_web/assets/js/game/helmet_control.mjs")
const config = JSON.parse(read("../src-tauri/tauri.conf.json"))
test("local gateway packages actual headset code without activating a pilot session", () => {
  assert.match(entry, /import \{HelmetClient\}/)
  assert.match(entry, /HelmetClient\.prototype\.start/)
  assert.doesNotMatch(entry, /new HelmetClient|\.start\(\)|\bWebSocket\b/)
  assert.match(read("../scripts/build-native-assets.mjs"), /spacenova_helmet_gateway/)
  assert.match(read("../scripts/stage-client.mjs"), /\["helmet_gateway\.js", "helmet_gateway\.js"\]/)
})
test("gateway has local-only permissions, strict HTTPS routes and an exact asset check", () => {
  const cap = config.app.security.capabilities[0]
  assert.equal(cap.local, true)
  assert.ok(cap.permissions.includes("allow-start-helmet-gateway"))
  assert.ok(cap.permissions.includes("allow-stop-helmet-gateway"))
  assert.match(gateway, /gateway_tls\(&app\)/)
  assert.match(gateway, /parse_request\(s, address\)/)
  assert.match(gateway, /resolver\.iter\(\)\.find_map/)
  assert.match(gateway, /connect-src 'self'/)
  assert.match(gateway, /timeout\(LIFETIME, serve/)
  assert.match(control, /invoke\("start_helmet_gateway", \{address\}\)/)
  assert.match(control, /invoke\("stop_helmet_gateway"\)/)
})

test("gateway uses bounded owned tasks without requiring Tokio macros", () => {
  assert.match(gateway, /Semaphore::new\(8\)/)
  assert.match(gateway, /JoinSet::new\(\)/)
  assert.match(gateway, /tasks\.try_join_next\(\)/)
  assert.match(gateway, /try_acquire_owned\(\)/)
  assert.doesNotMatch(gateway, /tokio::select!/)
})

test("native diagnostic is independently available with local or remote Phoenix", () => {
  assert.match(gateway, /const GATEWAY_PORT: u16 = 4460;/)
  assert.match(gateway, /SocketAddr::from\(\(ip, GATEWAY_PORT\)\)/)
  assert.match(control, /if \(gateway\) gateway.hidden = !available\n/)
  assert.match(control, /if \(!this.open \|\| !invoke \|\| this.gatewayPreparing \|\| this.relayPreparing\) return/)
  assert.match(control, /#helmet-gateway-start/)
  assert.match(control, /gatewayLabel.textContent = this.gatewayStatus/)
  assert.match(control, /label.textContent = this.relayStatus/)
  assert.match(control, /if \(this.nativeRelayInvoke\(\) && !this.gatewayPaired\) void this.stopGateway\(\)/)
  const legacy = read("../src-tauri/src/sbs_relay_probe.rs")
  assert.match(legacy, /SocketAddr::from\(\(ip, 4455\)\)/)
  assert.match(legacy, /strip_suffix\(":4443"\)/)
})

test("dev gateway reads only the fixed staged JS when embedded assets are unavailable", () => {
  assert.match(gateway, /#\[cfg\(debug_assertions\)\]/)
  assert.match(gateway, /env!\("CARGO_MANIFEST_DIR"\)/)
  assert.match(gateway, /\.join\("\.\.\/dist\/ui"\)\.join\(BUNDLE\)/)
  assert.match(gateway, /#\[cfg\(not\(debug_assertions\)\)\]/)
  assert.match(gateway, /Headset bundle resolved to HTML instead of JavaScript/)
  assert.match(gateway, /const BUNDLE: &str = "helmet_gateway\.js"/)
})

test("local pairing uses a fragment-only invitation and a distinct in-memory session", () => {
  assert.match(gateway, /helmet#\{invitation\}/)
  assert.match(gateway, /self\.invitation = None/)
  assert.match(gateway, /self\.session = Some\(session\.clone\(\)\)/)
  assert.match(gateway, /tokens_match\(expected, candidate\)/)
  assert.match(gateway, /pair\.session = None/)
  assert.match(entry, /history\.replaceState\(null, "", "\/helmet"\)/)
  assert.match(entry, /request\("\/helmet\/pair", "POST", invitation\)/)
  assert.match(entry, /request\("\/helmet\/session", "GET", session\)/)
  assert.doesNotMatch(entry, /localStorage|sessionStorage|document\.cookie/)
  assert.match(control, /publicUrl\.hash = ""/)
  assert.match(control, /invoke\("helmet_gateway_status"\)/)
  assert.ok(config.app.security.capabilities[0].permissions.includes("allow-helmet-gateway-status"))
})

test("paired gateway receives the existing filtered visual world without another upstream connection", () => {
  const legacy = read("../src-tauri/src/sbs_relay_probe.rs")
  assert.match(legacy, /sanitize_world\(&world\)\?/)
  assert.match(legacy, /helmet_gateway::publish_filtered_world\(&filtered, world.get\("gateway_view"\)\)/)
  assert.match(gateway, /Route::World\(since\)/)
  assert.match(gateway, /session_authorized\(&pairing, token\)/)
  assert.match(gateway, /MAX_WORLD_BYTES: usize = 256 \* 1024/)
  assert.match(gateway, /notified\.as_mut\(\)\.enable\(\)/)
  assert.match(gateway, /Some\(WorldFrame \{seq, body: Arc::new\(body\)\}\)/)
  assert.match(entry, /request\("\/helmet\/world\?since=" \+ since, "GET", session\)/)
  assert.match(entry, /Number\.isSafeInteger\(frame\.seq\)/)
  assert.match(entry, /frame\.seq <= since/)
  assert.match(control, /state\.frames_served > 0/)
})

test("local flight uses existing renderer without a server channel", () => {
  const local = read("../../../apps/spacenova_web/assets/js/game/local_gateway_helmet.mjs")
  assert.match(local, /extends HelmetClient/)
  assert.match(local, /this.applyWorld\(map, \{snap\}\)/)
  assert.match(local, /this.startRendering\(\)/)
  assert.match(local, /gatewayPresentation\(map, view\)/)
  assert.doesNotMatch(local, /new Socket|\.channel\.push\(|\.join\(\)/)
  assert.match(entry, /headset.acceptGatewayFrame\(frame\)/)
  assert.match(gateway, /fn visual_context\(/)
  assert.match(control, /this.gatewayPaired = state.paired === true/)
})

test("native SBS frames carry only projected navigation and apply it to the shared renderer", () => {
  const desktop = read("../../../apps/spacenova_web/assets/js/game/client.js")
  const local = read("../../../apps/spacenova_web/assets/js/game/local_gateway_helmet.mjs")
  assert.match(desktop, /navigation: projectGatewayNavigation\(this.navComputer\?\.solarNavigation\)/)
  assert.match(gateway, /fn visual_navigation\(/)
  assert.match(local, /this.navComputer.solarNavigation = projectGatewayNavigation\(view\?\.navigation\)/)
})

test("paired native gateway receives the desktop visual pose and exposes planetary diagnostics", () => {
  const desktop = read("../../../apps/spacenova_web/assets/js/game/client.js")
  const renderer = read("../../../apps/spacenova_web/assets/js/game/stereo_view.js")
  assert.match(desktop, /!\(this\.helmet\?\.status\?\.rendering \|\| this\.helmet\?\.gatewayPaired\)/)
  assert.match(renderer, /PLANET METADATA MISSING/)
  assert.match(renderer, /getWorldDirection\(new THREE\.Vector3\(\)\)/)
  assert.match(entry, /frame\.view\?\.navigation\?\.planetary_view\?\.body_id/)
})
