import test from "node:test"
import assert from "node:assert/strict"
import {existsSync, readFileSync} from "node:fs"
import {join} from "node:path"
import {fileURLToPath} from "node:url"
import {setTimeout as wait} from "node:timers/promises"
import {zoneLoading, destinationName} from "./zone_loading.mjs"
import {REQUIRED_EARTH_ID as id} from "./world_assets.mjs"

const earth = "sol:surface:earth:arrival_site"
const green = "sol:starbase:green"

function fixture(native = true) {
  const nodes = {}
  const events = []
  const win = {
    performance: {now: () => 100},
    setTimeout(fn, delay) { this.callback = fn; this.delay = delay; return 1 },
    clearTimeout() { this.callback = null },
    addEventListener(name, fn) { this[name] = fn },
    location: {reload: () => events.push("reload"), replace: url => events.push(url)},
  }
  const root = {
    dataset: {nativeClient: String(native)},
    setAttribute(key, value) { this[key] = value },
    removeAttribute(key) { delete this[key] },
    ownerDocument: {
      defaultView: win,
      querySelector(key) {
        return nodes[key] ??= {dataset: {}, hidden: true, addEventListener: win.addEventListener}
      },
    },
  }
  const loading = zoneLoading(root)
  loading.onEnter = () => events.push("release")
  return {loading, root, win, events, nodes, client: {channel: {state: "joined"}}}
}

test("sign-in and game share a screen, release inputs once and restore them after a draw", () => {
  const {loading, root, win, events, nodes, client} = fixture()
  loading.show("link", "Signing in", "Connecting")
  assert.equal(root.inert, true)
  assert.equal(root["aria-busy"], "true")
  assert.equal(nodes["#zone-loading"].hidden, false)
  win.keydown({stopImmediatePropagation: () => events.push("blocked")})
  assert.equal(zoneLoading(root), loading)
  loading.join("sol:mars")
  loading.rendered(client, 1000)
  assert.equal(loading.phase, "world")
  loading.scene("sol:mars", null, "Mars Orbit")
  assert.equal(nodes["#zone-destination"].textContent, "Mars Orbit")
  loading.rendered(client, 500)
  assert.equal(loading.active, true)
  loading.rendered(client, 520)
  assert.equal(loading.active, false)
  assert.equal(win.callback, null)
  assert.equal(root.inert, false)
  assert.equal(root["aria-busy"], undefined)
  win.keydown({stopImmediatePropagation: () => events.push("blocked")})
  assert.deepEqual(events, ["release", "blocked"])
})

test("an old sector, an unjoined channel or a stale shuttle pose cannot finish a transfer", () => {
  const {loading, client} = fixture()
  loading.scene("sol:earth", green)
  client.switchingRegion = true
  loading.rendered(client, 1000)
  assert.equal(loading.active, true)
  client.switchingRegion = false
  client.channel.state = "joining"
  loading.rendered(client, 1100)
  assert.equal(loading.active, true)
  Object.assign(client, {channel: {state: "joined"}, docked: true, dockedStationId: green})
  for (const station_id of [null, earth, green]) {
    client.stationPosition = station_id && {station_id}
    loading.rendered(client, 1200)
    assert.equal(loading.active, station_id !== green)
  }
})

function surface() {
  const ctx = fixture()
  ctx.loading.scene("sol:earth", earth)
  Object.assign(ctx.client, {
    docked: true, dockedStationId: earth,
    stationPosition: {station_id: earth, room_id: "earth_surface", terrain_data_id: id},
    stereoView: {hangar: {compiledSurfaceId: id, compiledStatus: "Unpacking terrain · 42%"}},
  })
  return ctx
}

test("Gateway waits for matching terrain, collision, equipment and pilot", () => {
  const {loading, client, nodes} = surface()
  assert.equal(nodes["#zone-destination"].textContent, "Continental Gateway")
  loading.rendered(client, 1000)
  assert.equal(nodes["#zone-activity"].textContent, "Unpacking terrain · 42%")
  client.stereoView.hangar.localCollision = {}
  client.surfaceEquipment = {status: () => "Synchronizing claims"}
  loading.rendered(client, 2000)
  assert.equal(nodes["#zone-activity"].textContent, "Synchronizing claims")
  client.compiledPlayer = {id: "other"}
  loading.rendered(client, 2500)
  assert.equal(loading.active, true)
  client.compiledPlayer = {id}
  loading.rendered(client, 2600)
  assert.equal(loading.active, false)
})

test("only the current map can fail and a later draw cannot clear its error", () => {
  const {loading, client, nodes, win, events} = surface()
  const interior = client.stereoView.hangar
  interior.compiledError = "Unreadable map"
  interior.compiledSurfaceId = "old"
  loading.rendered(client, 1000)
  assert.equal(loading.phase, "scene")
  interior.compiledSurfaceId = id
  loading.rendered(client, 1100)
  loading.rendered({channel: client.channel}, 1500)
  assert.equal(loading.phase, "error")
  assert.equal(nodes["#zone-activity"].textContent, "Unreadable map")
  assert.equal(nodes["#zone-recovery"].hidden, false)
  assert.equal(win.callback, null)
  assert.equal(nodes["#zone-launcher"].hidden, false)
  nodes["#zone-launcher"].click()
  assert.equal(events.at(-1), "./index.html")
})

test("slow joins offer recovery while automatic progress can continue", () => {
  const {loading, client, nodes, win, events} = fixture(false)
  loading.join("sol:free_1")
  assert.equal(win.delay, 20000)
  assert.equal(nodes["#zone-recovery"].hidden, true)
  win.callback()
  assert.equal(nodes["#zone-recovery"].hidden, false)
  assert.equal(nodes["#zone-launcher"].hidden, true)
  nodes["#zone-retry"].click()
  assert.equal(events.at(-1), "reload")
  loading.scene("sol:free_1")
  loading.rendered(client, 21000)
  assert.equal(loading.active, false)
  loading.join("sol:earth")
  assert.equal(nodes["#zone-recovery"].hidden, true)
  loading.hide()
  assert.equal(nodes["#zone-loading"].hidden, true)
})

test("use station and sector names for arrivals", () => {
  assert.equal(destinationName("sol:earth", green), "Green Starbase")
  assert.equal(destinationName("sol:free_1"), "Deep space")
  assert.equal(destinationName("sol:mercury"), "Mercury orbit")
  assert.equal(destinationName("1-1"), "Locating pilot")
})

const assets = process.env.SPACENOVA_EQG_ASSETS || fileURLToPath(new URL("../../../../../assets", import.meta.url))
const archive = join(assets, "systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg")

test("the installed Gateway archive reaches a supported spawn after the first equipment snapshot",
  {skip: !existsSync(archive) && "Gateway EQG is not installed", timeout: 30000}, async t => {
    const THREE = await import("three")
    const {buildCompiledSurface} = await import("./compiled_surface_art.mjs")
    const {CompiledPlayer} = await import("./compiled_player.mjs")
    const {SurfaceEquipmentInstances} = await import("./surface_equipment_instances.mjs")
    const {loading, client} = surface()
    const interior = {THREE, scene: new THREE.Scene(), lights: []}
    client.stereoView.hangar = interior
    const previous = globalThis.__TAURI__
    globalThis.__TAURI__ = {core: {invoke(command, args) {
      assert.equal(command, "world_asset_read")
      assert.equal(args.digest, id.slice(4))
      return readFileSync(archive)
    }}}
    // Node has no image decoder. Exercise the archive, geometry and collision path.
    t.mock.method(THREE.TextureLoader.prototype, "loadAsync", async () => new THREE.Texture())
    const equipment = client.surfaceEquipment = new SurfaceEquipmentInstances()
    t.after(() => {
      globalThis.__TAURI__ = previous
      equipment.clear()
      interior.disposeSurface?.()
    })
    buildCompiledSurface(interior, id)
    while (!interior.localCollision && !interior.compiledError) {
      loading.rendered(client, 3000)
      assert.equal(loading.phase, "scene")
      await wait(10, undefined, {signal: t.signal})
    }
    assert.equal(interior.compiledError, undefined)
    let reply
    client.channel.push = event => {
      assert.equal(event, "surface_equipment_snapshot")
      return {receive(type, fn) { if (type === "ok") reply = fn; return this }}
    }
    const context = {id, interior, world: interior.localCollision, channel: client.channel}
    assert.equal(equipment.sync(context), null)
    loading.rendered(client, 4000)
    assert.equal(loading.active, true)
    reply({surface_revision: id, protected_bounds: [], instances: []})
    await wait(0)
    const pose = {...client.stationPosition, x: 0, z: 8, yaw: 0}
    client.compiledPlayer = new CompiledPlayer(pose, equipment.sync(context), id)
    assert.ok(Number.isFinite(client.compiledPlayer.pose.y))
    loading.rendered(client, 5000)
    assert.equal(loading.active, false)
  })
