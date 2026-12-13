import test from "node:test"
import assert from "node:assert/strict"
import {surfacePadPlan, padInstanceGroups, siteSurfaceMaterial,
  PAD_HALF_M, PAD_LAYERS, PAD_MAX_RELIEF_M} from "./surface_pad_art.mjs"
import {SURFACE_FALLBACK} from "./earth_architecture_materials.mjs"

test("pad plan is deterministic and identical for every client", () => {
  const first = surfacePadPlan()
  assert.deepEqual(first, surfacePadPlan())
  assert.deepEqual(surfacePadPlan({lowPower: true}), surfacePadPlan({lowPower: true}))
  assert.ok(first.length > 0)
})

test("every decal stays on the pad and inside the flush relief budget", () => {
  for (const lowPower of [false, true]) {
    for (const p of surfacePadPlan({lowPower})) {
      assert.ok(Math.abs(p.x) + p.width_m / 2 <= PAD_HALF_M + 1e-9,
        `${p.role} overhangs the pad in X`)
      assert.ok(Math.abs(p.z) + p.depth_m / 2 <= PAD_HALF_M + 1e-9,
        `${p.role} overhangs the pad in Z`)
      assert.ok(p.width_m > 0 && p.depth_m > 0 && p.height_m > 0)
      assert.ok(p.base_m >= 0.12 - 1e-9, `${p.role} sinks below the pad surface`)
      assert.ok(p.base_m + p.height_m <= PAD_MAX_RELIEF_M + 1e-9,
        `${p.role} would read as an obstacle`)
    }
  }
})

test("each role occupies its own vertical band so coplanar decals cannot z-fight", () => {
  const tops = new Map()
  for (const p of surfacePadPlan()) {
    const band = p.base_m + ":" + (p.base_m + p.height_m)
    if (!tops.has(band)) tops.set(band, new Set())
    tops.get(band).add(p.role)
  }
  // Roles may share a band only when they are the same painted layer.
  for (const [band, roles] of tops) {
    const layers = new Set([...roles].map(role => {
      const entry = Object.entries(PAD_LAYERS)
        .find(([, l]) => band === l.base_m + ":" + (l.base_m + l.height_m))
      return entry?.[0]
    }))
    assert.equal(layers.size, 1, `band ${band} mixes layers`)
    assert.ok([...layers][0], `band ${band} is not a declared layer`)
  }
  const seam = PAD_LAYERS.seam, paint = PAD_LAYERS.paint, marker = PAD_LAYERS.marker
  assert.ok(seam.base_m + seam.height_m < paint.base_m)
  assert.ok(paint.base_m + paint.height_m < marker.base_m + marker.height_m)
})

test("plan covers the commissioned surface treatment without inventing props", () => {
  const roles = new Set(surfacePadPlan().map(p => p.role))
  for (const role of ["slab_seam", "perimeter", "guide", "safety", "designation",
    "edge_light", "service_lane", "lane_edge"]) {
    assert.ok(roles.has(role), "missing " + role)
  }
  // Only the freight service lane carries a textured surface role; painted and
  // emissive details stay untextured so they survive a missing asset pack.
  const textured = surfacePadPlan().filter(p => p.material)
  assert.deepEqual([...new Set(textured.map(p => p.role))], ["service_lane"])
  assert.ok(textured.every(p => p.material === "asphalt"))
})

test("low power thins repeated dressing but keeps the same layout", () => {
  const full = surfacePadPlan(), lean = surfacePadPlan({lowPower: true})
  assert.deepEqual(new Set(lean.map(p => p.role)), new Set(full.map(p => p.role)))
  assert.ok(lean.length < full.length)
  const count = (parts, role) => parts.filter(p => p.role === role).length
  for (const role of ["slab_seam", "perimeter", "safety", "designation", "service_lane"]) {
    assert.equal(count(lean, role), count(full, role), role + " must not change")
  }
  assert.ok(count(lean, "edge_light") < count(full, "edge_light"))
  assert.ok(count(lean, "guide") < count(full, "guide"))
})

test("repeated dressing is grouped for instancing and text is never instanced", () => {
  const plan = surfacePadPlan()
  const {instanced, single} = padInstanceGroups(plan)
  assert.equal(instanced.reduce((n, g) => n + g.length, 0) + single.length, plan.length)
  assert.ok(instanced.length > 0)
  for (const members of instanced) {
    assert.ok(members.length >= 4)
    const [first] = members
    assert.ok(members.every(p => p.role === first.role && p.width_m === first.width_m &&
      p.depth_m === first.depth_m && p.height_m === first.height_m &&
      p.color === first.color && p.material === first.material))
    assert.ok(members.every(p => !p.text))
  }
  assert.ok(single.some(p => p.text))
  // Instancing must materially reduce the per-frame draw calls.
  assert.ok(instanced.length + single.length < plan.length / 2)
})

// Measured from a running client on the real Poly Haven pack: the lit textured
// concrete pad. The flat fallback the pad falls back to is lighter and cooler.
const LIT_CONCRETE = 0x47463e
const luminance = hex => 0.2126 * ((hex >> 16) & 255) +
  0.7152 * ((hex >> 8) & 255) + 0.0722 * (hex & 255)

test("the decal palette is calibrated against the real paving, not the placeholder", () => {
  const plan = surfacePadPlan()
  const seam = plan.find(p => p.role === "slab_seam")
  // A joint must read as recessed on the textured pad and on the flat
  // fallback alike. Picking a value darker than only the old placeholder is
  // what made the joints show up as pale stripes over the real concrete.
  assert.ok(luminance(seam.color) < luminance(LIT_CONCRETE) - 10,
    "expansion joints must be clearly darker than the lit paving")
  assert.ok(luminance(seam.color) < luminance(SURFACE_FALLBACK.concrete.color) - 10,
    "expansion joints must also be darker than the untextured fallback")
  // Painted markings have to stay legible against both.
  for (const p of plan.filter(p => ["perimeter", "guide", "safety", "lane_edge",
    "edge_light"].includes(p.role))) {
    assert.ok(luminance(p.color) > luminance(LIT_CONCRETE) + 25,
      `${p.role} must read as paint on the textured pad`)
    assert.ok(luminance(p.color) > luminance(SURFACE_FALLBACK.concrete.color) + 10,
      `${p.role} must still read as paint on the untextured fallback`)
  }
  assert.equal(plan.filter(p => luminance(p.color) < luminance(seam.color)).length, 0,
    "the joint should be the darkest thing on the pad")
})

test("site approach roles resolve to the intended architectural surfaces", () => {
  assert.equal(siteSurfaceMaterial("paving"), "concrete")
  assert.equal(siteSurfaceMaterial("restricted_apron"), "asphalt")
  for (const role of ["edge", "guide", "hazard", "unknown", undefined]) {
    assert.equal(siteSurfaceMaterial(role), null)
  }
})

test("an implausible pad size produces no decals at all", () => {
  for (const padHalf of [NaN, 0, 19, 201, "42", null]) {
    assert.deepEqual(surfacePadPlan({padHalf}), [])
  }
})
