import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {architectureTexturePlan, scaleBoxUvs, installArchitectureMaterials,
  SURFACE_TILE_M, SURFACE_FALLBACK} from "./earth_architecture_materials.mjs"

const uri = "data:image/jpeg;base64," + "A".repeat(64)
const png = "data:image/png;base64," + "B".repeat(64)
const pack = (surfaces, resolution = "1k") => ({source: "Poly Haven / CC0", resolution, surfaces})
const full = () => pack({
  concrete: {albedo: {uri}, normal: {uri: png}, roughness: {uri}, ao: {uri}},
  asphalt: {albedo: {uri}, normal: {uri: png}, roughness: {uri}},
  corrugated_iron: {albedo: {uri}, normal: {uri: png}, roughness: {uri}, metalness: {uri}},
})

test("an empty pack has no load plan regardless of locally installed assets", () => {
  assert.deepEqual(architectureTexturePlan(null), [])
})

test("512-pixel packs produced by the preparation script are supported", () => {
  assert.equal(architectureTexturePlan(pack({concrete: {albedo: {uri}}}, "512")).length, 1)
})

test("a valid pack flattens into one entry per declared map", () => {
  const plan = architectureTexturePlan(full())
  assert.equal(plan.length, 11)
  assert.deepEqual(new Set(plan.map(p => p.surface)),
    new Set(["concrete", "asphalt", "corrugated_iron"]))
  assert.ok(plan.every(p => p.uri.startsWith("data:image/")))
})

test("low power loads base colour only", () => {
  const plan = architectureTexturePlan(full(), true)
  assert.equal(plan.length, 3)
  assert.ok(plan.every(p => p.role === "albedo"))
})

test("malformed packs are rejected and a bad surface cannot poison the others", () => {
  assert.deepEqual(architectureTexturePlan(null), [])
  assert.deepEqual(architectureTexturePlan("pack"), [])
  assert.deepEqual(architectureTexturePlan(pack({concrete: {albedo: {uri}}}, "4k")), [])
  assert.deepEqual(architectureTexturePlan(pack({concrete: {normal: {uri: png}}})), [],
    "a surface without base colour must be dropped")
  assert.deepEqual(architectureTexturePlan(pack({concrete: {albedo: {uri: "https://x/y.jpg"}}})), [],
    "only embedded data URIs are accepted")
  const mixed = architectureTexturePlan(pack({
    concrete: {albedo: {uri}},
    asphalt: {albedo: {uri}, normal: {uri: "javascript:alert(1)"}},
  }))
  assert.deepEqual(mixed, [{surface: "concrete", role: "albedo", uri}])
  assert.deepEqual(architectureTexturePlan(pack({unknown_surface: {albedo: {uri}}})), [])
})

test("box UVs tile at a fixed world size on every face", () => {
  const geometry = new THREE.BoxGeometry(84, .12, 84)
  const uv = geometry.getAttribute("uv").array
  scaleBoxUvs(uv, 84, .12, 84, SURFACE_TILE_M.concrete)
  const face = index => Array.from(uv.slice(index * 8, index * 8 + 8))
  // +y is the walkable top face: 84 m across a 4 m slab is 21 repeats.
  assert.equal(Math.max(...face(2).filter((_, i) => i % 2 === 0)), 21)
  assert.equal(Math.max(...face(2).filter((_, i) => i % 2 === 1)), 21)
  // The thin side faces stay under one repeat vertically rather than stretching.
  assert.ok(Math.max(...face(0).filter((_, i) => i % 2 === 1)) < 1)
  geometry.dispose()
})

test("UV scaling refuses dimensions it cannot tile", () => {
  assert.throws(() => scaleBoxUvs(new Float32Array(10), 1, 1, 1, 1), /box UV/i)
  assert.throws(() => scaleBoxUvs(new Float32Array(48), 1, 1, 1, 0), /positive/)
  assert.throws(() => scaleBoxUvs(new Float32Array(48), 0, 1, 1, 4), /positive/)
})

test("install returns usable fallback materials with no pack and never leaks", () => {
  const installed = installArchitectureMaterials(THREE, {data: null})
  const concrete = installed.material("concrete")
  assert.ok(concrete.isMeshStandardMaterial)
  assert.equal(concrete.color.getHex(), SURFACE_FALLBACK.concrete.color)
  assert.equal(concrete.map, null, "no pack means no texture")
  // Repeated lookups share one material instead of duplicating per mesh.
  assert.equal(installed.material("concrete"), concrete)
  assert.equal(installed.material("nonexistent"), null)
  assert.equal(installed.tileSize, SURFACE_TILE_M)
  let disposals = 0
  concrete.addEventListener("dispose", () => disposals++)
  installed.dispose()
  assert.equal(disposals, 1)
  installed.dispose()
  assert.equal(disposals, 1, "a second scene exit must not dispose twice")
})

test("low power drops metalness from the fallback surfaces", () => {
  const lean = installArchitectureMaterials(THREE, {data: null, lowPower: true})
  assert.equal(lean.material("corrugated_iron").metalness, 0)
  lean.dispose()
  const full = installArchitectureMaterials(THREE, {data: null})
  assert.equal(full.material("corrugated_iron").metalness,
    SURFACE_FALLBACK.corrugated_iron.metalness)
  full.dispose()
})

test("a pack is ignored without a document to decode it", async () => {
  const installed = installArchitectureMaterials(THREE, {data: full()})
  assert.equal(await installed.ready, false)
  assert.equal(installed.material("concrete").map, null)
  installed.dispose()
})

test("decoded base color and roughness are not multiplied by fallback swatches", async () => {
  const previous = globalThis.document
  globalThis.document = {}
  class Loader {
    load(_uri, success) { success(new THREE.Texture()) }
  }
  try {
    const installed = installArchitectureMaterials({...THREE, TextureLoader:Loader}, {
      data:pack({concrete:{albedo:{uri}, roughness:{uri}}})
    })
    assert.equal(await installed.ready,true)
    const surface = installed.material("concrete")
    assert.equal(surface.color.getHex(),0xffffff)
    assert.equal(surface.roughness,1)
    assert.equal(surface.map.colorSpace,THREE.SRGBColorSpace)
    assert.equal(surface.roughnessMap.colorSpace,THREE.NoColorSpace)
    installed.dispose()
  } finally {
    if (previous === undefined) delete globalThis.document
    else globalThis.document = previous
  }
})
