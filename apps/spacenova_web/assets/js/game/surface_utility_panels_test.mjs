import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {utilityPanelPlan, withinClearedBand, panelHalfExtents,
  PANEL, PILOT_RADIUS_M, SOURCE_MODEL_M} from "./surface_utility_panels.mjs"
import {COMMISSIONED_BOXES, id} from "./surface_layout_fixture.mjs"
import {buildEarthSurface} from "./earth_surface_art.mjs"
import {architectureModel} from "./earth_architecture_materials.mjs"

const GROUND = -4.75
const facility = name => utilityPanelPlan(COMMISSIONED_BOXES)
  .find(p => p.facility_id === id(name))

test("every commissioned building gets exactly one panel", () => {
  const plan = utilityPanelPlan(COMMISSIONED_BOXES)
  assert.equal(plan.length, 3)
  assert.deepEqual(plan.map(p => p.facility_id).sort(), [
    id("freight_depot"), id("freight_office"), id("shuttle_terminal"),
  ].sort())
  assert.equal(new Set(plan.map(p => p.facility_id)).size, 3)
})

test("panels keep a consistent size and the source model's proportions", () => {
  const plan = utilityPanelPlan(COMMISSIONED_BOXES)
  for (const p of plan) {
    assert.equal(p.width_m, PANEL.width_m)
    assert.equal(p.depth_m, PANEL.depth_m)
    assert.equal(p.height_m, PANEL.height_m)
    assert.equal(p.base_m, PANEL.base_m, "all three mount at the same height")
  }
  // Fitting the prop must not visibly stretch it.
  const source = SOURCE_MODEL_M.width / SOURCE_MODEL_M.height
  assert.ok(Math.abs(PANEL.width_m / PANEL.height_m - source) < 0.01)
  const sourceDepth = SOURCE_MODEL_M.depth / SOURCE_MODEL_M.height
  assert.ok(Math.abs(PANEL.depth_m / PANEL.height_m - sourceDepth) < 0.01)
})

test("no panel reaches past the band the server already keeps clear", () => {
  // This is what lets the panels be purely decorative: they occupy space the
  // pilot can never walk into, so no collider changes and no route narrows.
  assert.ok(PANEL.depth_m < PILOT_RADIUS_M, "a panel may not out-reach the pilot radius")
  for (const p of utilityPanelPlan(COMMISSIONED_BOXES)) {
    assert.ok(withinClearedBand(p), `${p.facility_id} escapes the cleared band`)
    const [halfX, halfZ] = panelHalfExtents(p)
    const w = p.wall
    const margin = Math.min(
      (p.x - halfX) - (w.x - w.width_m / 2 - PILOT_RADIUS_M),
      (w.x + w.width_m / 2 + PILOT_RADIUS_M) - (p.x + halfX),
      (p.z - halfZ) - (w.z - w.depth_m / 2 - PILOT_RADIUS_M),
      (w.z + w.depth_m / 2 + PILOT_RADIUS_M) - (p.z + halfZ))
    assert.ok(margin >= 0, `${p.facility_id} margin ${margin}`)
  }
})

test("a panel turned onto a wall running along Z is measured the right way round", () => {
  const depot = facility("freight_depot")
  assert.equal(Math.round(depot.yaw * 180 / Math.PI), -90)
  assert.deepEqual(panelHalfExtents(depot), [PANEL.depth_m / 2, PANEL.width_m / 2])
  const flank = facility("shuttle_terminal")
  assert.equal(Math.round(flank.yaw * 180 / Math.PI), 180)
  assert.deepEqual(panelHalfExtents(flank), [PANEL.width_m / 2, PANEL.depth_m / 2])
})

test("panels avoid every public entrance face", () => {
  // Terminal entrance is the east face at x -50; office entrance the west
  // face at x 50. Both panels sit on a north flank instead.
  const terminal = facility("shuttle_terminal")
  assert.ok(terminal.z < -20, "terminal panel must be outside the north wall")
  assert.ok(terminal.x < -50, "terminal panel must not sit off the entrance face")
  const office = facility("freight_office")
  assert.ok(office.z < 20, "office panel must be outside the north wall")
  assert.ok(office.x > 50, "office panel must not sit off the entrance face")
  // Neither panel may overlap the six-wide door gap on its building's face.
  for (const [panel, doorZ] of [[terminal, 0], [office, 35]]) {
    const [, halfZ] = panelHalfExtents(panel)
    assert.ok(Math.abs(panel.z - doorZ) - halfZ > 3,
      "panel must stay clear of the entrance gap")
  }
})

test("the depot panel sits on the loading side and clear of the sealed shutter", () => {
  const depot = facility("freight_depot")
  // Pad-facing wall is at x 50..50.4; the panel mounts outside it.
  assert.ok(depot.x < 50 && depot.x > 48.5)
  // The facade pass centres a shutter of min(16, span*0.48) on the wall.
  const shutterHalf = Math.min(16, 40 * 0.48) / 2
  const [, halfZ] = panelHalfExtents(depot)
  assert.ok(Math.abs(depot.z - -40) - halfZ > shutterHalf,
    "panel overlaps the loading shutter")
})

test("an absent or malformed layout places no panels at all", () => {
  for (const input of [[], null, "boxes", [{kind: "wall"}]]) {
    assert.deepEqual(utilityPanelPlan(input), [])
  }
  // A roof alone is not a commissioned building.
  const roofOnly = COMMISSIONED_BOXES.filter(b => b.kind === "roof")
  assert.deepEqual(utilityPanelPlan(roofOnly), [])
})

test("embedded model entries are validated before use", () => {
  assert.equal(architectureModel("utility_box_01", null), null)
  assert.equal(architectureModel("utility_box_01", {models: {}}), null)
  assert.equal(architectureModel("utility_box_01",
    {models: {utility_box_01: {base64: "not base64!", triangles: 10}}}), null)
  assert.equal(architectureModel("utility_box_01",
    {models: {utility_box_01: {base64: "AAAA", triangles: 0}}}), null)
  const good = {base64: "AAAA", triangles: 1800}
  assert.equal(architectureModel("utility_box_01", {models: {utility_box_01: good}}), good)
})

// interior.parseGltf is shared with the vegetation renderer, so a stub that
// answers every caller would have the tree pack install the panel model as
// its own LODs. Answer only for the panel's own bytes.
function panelParser(scene, panelBytes) {
  return buffer => buffer.byteLength === panelBytes
    ? Promise.resolve({scene})
    : Promise.reject(new Error("not the utility panel payload"))
}

// Those rejected tree loads log by design; keep the suite output readable.
function quiet(run) {
  const warn = console.warn
  console.warn = () => {}
  return Promise.resolve().then(run).finally(() => { console.warn = warn })
}

function stubInterior(extra = {}) {
  return {
    THREE, scene: new THREE.Scene(), materials: [], geometries: [], textures: [],
    lights: [], signTexts: [], lowPower: false, ...extra,
  }
}
const panelNodes = group => group.children.filter(c => c.userData.utilityPanel)
const standIns = group => panelNodes(group).filter(c => !c.userData.sharedModel)

test("three panels are mounted, and stand in when the pack has no model", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  const group = interior.node.children.find(c => c.isGroup)
  interior.setSurfaceStructures(COMMISSIONED_BOXES)
  // Without an embedded model every building still shows a panel.
  const plan = utilityPanelPlan(COMMISSIONED_BOXES)
  const mounted = standIns(group)
  assert.equal(panelNodes(group).length, plan.length)
  assert.equal(mounted.length, plan.length)
  assert.deepEqual(new Set(panelNodes(group).map(c => c.userData.utilityPanel)),
    new Set(plan.map(p => p.facility_id)))
  for (const p of plan) {
    const node = mounted.find(c => Math.abs(c.position.x - p.x) < 1e-6 &&
      Math.abs(c.position.z - p.z) < 1e-6)
    assert.ok(node, `${p.facility_id} has no mounted panel`)
    assert.equal(node.position.y, GROUND + p.base_m)
    assert.ok(Math.abs(node.rotation.y - p.yaw) < 1e-9)
    assert.ok(node.children.length >= 1)
  }
  interior.disposeSurface()
})

test("an embedded model is cloned per building and disposed exactly once", async () => {
  const source = new THREE.Group()
  const mesh = new THREE.Mesh(
    new THREE.BoxGeometry(SOURCE_MODEL_M.width, SOURCE_MODEL_M.height, SOURCE_MODEL_M.depth),
    new THREE.MeshStandardMaterial())
  source.add(mesh)
  let disposals = 0
  mesh.geometry.addEventListener("dispose", () => disposals++)

  const interior = stubInterior({
    architecturePack: {models: {utility_box_01: {base64: "AAAA", triangles: 1800}}},
    parseGltf: panelParser(source, 3),
  })
  await quiet(async () => {
    buildEarthSurface(interior)
    const group = interior.node.children.find(c => c.isGroup)
    interior.setSurfaceStructures(COMMISSIONED_BOXES)
    for (let i = 0; i < 8; i++) await Promise.resolve()

    const clones = panelNodes(group).filter(c => c.userData.sharedModel)
    assert.equal(clones.length, 3, "the arriving model replaces the stand-ins")
    assert.equal(standIns(group).length, 0)
    // Clones borrow the source geometry; clearing them must not dispose it.
    interior.setSurfaceStructures([])
    assert.equal(disposals, 0, "clearing clones must not dispose shared geometry")
    interior.disposeSurface()
    assert.equal(disposals, 1, "the source model is disposed once on scene exit")
    interior.disposeSurface()
    assert.equal(disposals, 1, "a second exit must not dispose twice")
  })
})

test("a model that fails to parse leaves the stand-in panels in place", async () => {
  const interior = stubInterior({
    architecturePack: {models: {utility_box_01: {base64: "AAAA", triangles: 1800}}},
    parseGltf: () => Promise.reject(new Error("corrupt model")),
  })
  await quiet(async () => {
    buildEarthSurface(interior)
    const group = interior.node.children.find(c => c.isGroup)
    interior.setSurfaceStructures(COMMISSIONED_BOXES)
    for (let i = 0; i < 8; i++) await Promise.resolve()
    assert.equal(standIns(group).length, 3)
    interior.disposeSurface()
  })
})
