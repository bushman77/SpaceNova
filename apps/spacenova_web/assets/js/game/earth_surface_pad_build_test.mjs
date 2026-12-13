import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {buildEarthSurface} from "./earth_surface_art.mjs"
import {PAD_HALF_M, PAD_THICKNESS_M, PAD_MAX_RELIEF_M} from "./surface_pad_art.mjs"
import {SURFACE_FALLBACK} from "./earth_architecture_materials.mjs"

// The authoritative terrain offset the surface renderer builds against.
const GROUND = -4.75
const prefix = "sol:surface:earth:continental_gateway:"
const roof = (id, x, z, w, d, h) =>
  ({facility_id: prefix + id, kind: "roof", x, z, width_m: w, depth_m: d, base_m: h, height_m: .3})
const wall = (id, x, z, d, h) =>
  ({facility_id: prefix + id, kind: "wall", x, z, width_m: .4, depth_m: d, base_m: 0, height_m: h})
const layout = [
  roof("shuttle_terminal", -60, 0, 20, 40, 18),
  wall("shuttle_terminal", -50.2, -11.5, 17, 18),
  wall("shuttle_terminal", -50.2, 11.5, 17, 18),
  roof("freight_depot", 60, -40, 20, 40, 24),
  wall("freight_depot", 50.2, -40, 40, 24),
]

function stubInterior(lowPower = false) {
  return {
    THREE, scene: new THREE.Scene(), materials: [], geometries: [], textures: [],
    lights: [], signTexts: [], lowPower,
    // The pad slice needs no tree pack. Omitting the glTF parser keeps the
    // vegetation renderer on its no-model path instead of decoding payloads.
  }
}

function meshes(node) {
  const found = []
  node.traverse(child => { if (child.isMesh || child.isInstancedMesh) found.push(child) })
  return found
}

test("the pad keeps its commissioned footprint, thickness and elevation", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  const pad = interior.node.children.find(c =>
    c.geometry?.parameters?.width === PAD_HALF_M * 2 &&
    c.geometry?.parameters?.depth === PAD_HALF_M * 2)
  assert.ok(pad, "the 84 x 84 pad mesh must still exist")
  assert.equal(pad.geometry.parameters.height, PAD_THICKNESS_M)
  assert.equal(pad.position.x, 0)
  assert.equal(pad.position.z, 0)
  assert.equal(pad.position.y, GROUND + PAD_THICKNESS_M / 2)
  interior.disposeSurface()
})

test("no pad decal rises far enough to read as an obstacle", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  interior.setSurfaceStructures(layout)
  const ceiling = GROUND + PAD_MAX_RELIEF_M + 1e-9
  for (const mesh of meshes(interior.node)) {
    const parameters = mesh.geometry?.parameters
    if (!parameters || typeof parameters.height !== "number") continue
    // Only consider ground-level detail; walls, roofs and the canopy are
    // existing commissioned geometry and are deliberately tall.
    const top = mesh.position.y + parameters.height / 2
    if (top > GROUND + 1) continue
    assert.ok(top <= ceiling, `a ground decal reaches ${top}, above ${ceiling}`)
  }
  interior.disposeSurface()
})

test("architectural surfaces are shared, not duplicated per mesh", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  interior.setSurfaceStructures(layout)
  const all = meshes(interior.node)
  const asphalt = all.filter(m => m.material?.color?.getHex() === SURFACE_FALLBACK.asphalt.color)
  assert.ok(asphalt.length >= 2,
    "the pad service lane and the restricted apron both use asphalt")
  assert.equal(new Set(asphalt.map(m => m.material)).size, 1,
    "one asphalt material must serve every asphalt mesh")
  // The installer owns these materials and disposes them itself; handing them
  // to the host arrays as well would dispose them twice on scene exit.
  for (const mesh of asphalt) {
    assert.ok(!interior.materials.includes(mesh.material))
  }
  const pad = interior.node.children.find(c =>
    c.geometry?.parameters?.width === PAD_HALF_M * 2)
  assert.ok(!interior.materials.includes(pad.material))
  interior.disposeSurface()
})

test("structures rebuild only when the authoritative payload changes", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  const group = interior.node.children.find(c => c.isGroup)
  assert.ok(group, "structure group must exist")
  interior.setSurfaceStructures([])
  assert.equal(group.children.length, 0, "an empty layout must not invent buildings")
  interior.setSurfaceStructures(layout)
  const built = group.children.length
  assert.ok(built > 0)
  const first = group.children[0]
  interior.setSurfaceStructures(layout)
  assert.equal(group.children[0], first, "an identical payload must not rebuild")
  interior.setSurfaceStructures([])
  assert.equal(group.children.length, 0, "disabling structures must clear them")
  interior.disposeSurface()
})

test("a malformed layout clears structures instead of floating buildings", () => {
  const interior = stubInterior()
  buildEarthSurface(interior)
  const group = interior.node.children.find(c => c.isGroup)
  interior.setSurfaceStructures(layout)
  assert.ok(group.children.length > 0)
  for (const bad of [null, "boxes", [{kind: "wall"}], [{...layout[0], width_m: NaN}]]) {
    interior.setSurfaceStructures(bad)
    assert.equal(group.children.length, 0, "rejected layouts must leave nothing behind")
    interior.setSurfaceStructures(layout)
  }
  interior.disposeSurface()
})

test("repeated scene entry and exit disposes every resource exactly once", () => {
  for (const lowPower of [false, true]) {
    const disposals = new Map()
    const watch = resource => {
      if (!resource || disposals.has(resource)) return
      disposals.set(resource, 0)
      resource.addEventListener("dispose", () => disposals.set(resource, disposals.get(resource) + 1))
    }
    for (let cycle = 0; cycle < 3; cycle++) {
      const interior = stubInterior(lowPower)
      buildEarthSurface(interior)
      interior.setSurfaceStructures(layout)
      interior.updateSurface({x: 0, z: 0})
      for (const mesh of meshes(interior.node)) {
        watch(mesh.geometry)
        watch(mesh.material)
      }
      for (const resource of [...interior.geometries, ...interior.materials, ...interior.textures]) {
        watch(resource)
      }
      // The host releases its own arrays after the surface hook runs.
      interior.disposeSurface()
      for (const resource of [...interior.geometries, ...interior.materials, ...interior.textures]) {
        resource.dispose()
      }
    }
    const leaked = [...disposals].filter(([, count]) => count === 0)
    const doubled = [...disposals].filter(([, count]) => count > 1)
    assert.equal(leaked.length, 0, `${leaked.length} resources were never disposed`)
    assert.equal(doubled.length, 0, `${doubled.length} resources were disposed more than once`)
  }
})

test("low power builds the same pad with thinner dressing", () => {
  const counts = []
  for (const lowPower of [false, true]) {
    const interior = stubInterior(lowPower)
    buildEarthSurface(interior)
    const pad = interior.node.children.find(c =>
      c.geometry?.parameters?.width === PAD_HALF_M * 2)
    assert.equal(pad.position.y, GROUND + PAD_THICKNESS_M / 2)
    counts.push(meshes(interior.node).length)
    interior.disposeSurface()
  }
  assert.ok(counts[1] <= counts[0], "low power must not add geometry")
})
