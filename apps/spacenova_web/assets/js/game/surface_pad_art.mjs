// Deterministic arrival-pad surface treatment for the Continental Gateway.
//
// Every part is a flush or low-profile decal laid on the existing 84 x 84
// concrete pad. Nothing here changes the pad dimensions, the authoritative
// terrain elevation, the shuttle interaction area or any collision shape:
// the server remains the sole authority for movement. The plan is a pure
// function of the pad constants, so desktop, browser and SBS clients derive
// byte-identical placement without consulting the server or any RNG.
export const PAD_HALF_M = 42
export const PAD_THICKNESS_M = .12
const SLAB_M = 12

// Distinct vertical bands per role. No two roles share a top plane, which is
// what keeps coplanar decals from z-fighting on low-precision depth buffers.
// The tallest band stays well under a step height so none of it reads as an
// obstacle in the walkable arrival and return route.
export const PAD_LAYERS = Object.freeze({
  seam: {base_m: PAD_THICKNESS_M, height_m: .010},
  surface: {base_m: PAD_THICKNESS_M, height_m: .018},
  paint: {base_m: .138, height_m: .014},
  marker: {base_m: .138, height_m: .046},
})
export const PAD_MAX_RELIEF_M = .19

const LAYER_OF = {
  slab_seam: "seam",
  service_lane: "surface",
  perimeter: "paint",
  lane_edge: "paint",
  guide: "paint",
  safety: "paint",
  designation: "paint",
  edge_light: "marker",
}

// Surface material roles resolved by the client material installer. Painted
// and emissive details stay untextured so they remain legible if the optional
// Poly Haven pack is absent.
const MATERIAL_OF = {
  slab_seam: null,
  service_lane: "asphalt",
  perimeter: null,
  lane_edge: null,
  guide: null,
  safety: null,
  designation: null,
  edge_light: null,
}

// Calibrated against the real Poly Haven concrete, not the flat placeholder
// the pad used before this pass. Lit in game the textured pad measures about
// RGB 71,70,62; the old placeholder was 112,123,125. A joint picked to be
// darker than the placeholder came out lighter and cooler than the asset and
// read as a pale stripe. Every value here must stay on the correct side of
// both references: the joint darker than either, the paint lighter than both.
const COLOR_OF = {
  slab_seam: 0x2d2f2a,
  service_lane: 0x3b3f42,
  perimeter: 0xf2c14e,
  lane_edge: 0xe0b457,
  guide: 0xd6e4e6,
  safety: 0xe8f1f2,
  designation: 0xe8f1f2,
  edge_light: 0x9ff0ff,
}

// Emissive edge markers and painted lines use unlit materials so they stay
// readable under the single directional sun without extra scene lights.
const BASIC_ROLES = new Set(["perimeter", "lane_edge", "guide", "safety", "edge_light"])

// The freight service lane occupies the pad's depot-facing quadrant and meets
// the existing restricted apron at the pad edge. It is an asphalt-surfaced
// industrial lane, not a new entrance or a public walkway.
const LANE = {x: 33, z: -27, width_m: 18, depth_m: 26}
// Keep-clear band around the existing open-air return terminal canopy.
const KEEP_CLEAR = {x: 0, z: -3, width_m: 22, depth_m: 18}
const BOARDING_Z = 7.5
const DESIGNATION = {x: 0, z: -30, width_m: 26, depth_m: 5.5, text: "CONTINENTAL GATEWAY"}

function part(role, x, z, width_m, depth_m, extra) {
  const layer = PAD_LAYERS[LAYER_OF[role]]
  return {
    role,
    x,
    z,
    width_m,
    depth_m,
    base_m: layer.base_m,
    height_m: layer.height_m,
    color: COLOR_OF[role],
    material: MATERIAL_OF[role],
    basic: BASIC_ROLES.has(role),
    ...extra,
  }
}

function seamOffsets(half, step) {
  const offsets = []
  for (let v = -half + step; v < half - 1e-9; v += step) offsets.push(Number(v.toFixed(6)))
  return offsets
}

function dashes(role, from, to, z, spacing, width, depth) {
  const parts = []
  const direction = Math.sign(to - from)
  const span = Math.abs(to - from)
  for (let offset = 0; offset <= span + 1e-9; offset += spacing) {
    parts.push(part(role, from + direction * offset, z, width, depth))
  }
  return parts
}

/**
 * Build the complete pad decal plan.
 *
 * Low-power SBS keeps the identical layout and only thins the repeated
 * dressing, so the two builds never disagree about where anything is.
 */
export function surfacePadPlan({lowPower = false, padHalf = PAD_HALF_M} = {}) {
  if (!Number.isFinite(padHalf) || padHalf < 20 || padHalf > 200) return []
  const parts = []
  const inner = padHalf - 4
  const span = inner * 2

  // Expansion joints on a regular bay spacing. The paving material carries
  // its own much finer slab pattern, so these stay narrow and dark and read
  // as the widely spaced structural joints a real apron has, rather than
  // competing with the texture's own joints.
  for (const offset of seamOffsets(padHalf, SLAB_M)) {
    parts.push(part("slab_seam", offset, 0, .12, padHalf * 2))
    parts.push(part("slab_seam", 0, offset, padHalf * 2, .12))
  }

  // Restrained painted perimeter, inset so it never overhangs the pad edge.
  for (const x of [-inner, inner]) parts.push(part("perimeter", x, 0, 1, span))
  for (const z of [-inner, inner]) parts.push(part("perimeter", 0, z, span, 1))

  // Asphalt freight service lane plus its painted boundary and stop bars.
  if (LANE.x + LANE.width_m / 2 <= padHalf + 1e-9) {
    parts.push(part("service_lane", LANE.x, LANE.z, LANE.width_m, LANE.depth_m))
    parts.push(part("lane_edge", LANE.x - LANE.width_m / 2 + .35, LANE.z, .3, LANE.depth_m))
    for (const sign of [-1, 1]) {
      parts.push(part("lane_edge", LANE.x, LANE.z + sign * (LANE.depth_m / 2 - .35),
        LANE.width_m, .3))
    }
  }

  // Directional guidance toward the two public building approaches. Both runs
  // are axis aligned and stop at the pad edge, where the existing site paving
  // continues to the actual terminal and office door gaps.
  const spacing = lowPower ? 5.2 : 2.6
  parts.push(...dashes("guide", -16, -(padHalf - 2), 0, spacing, .9, .22))
  parts.push(...dashes("guide", 16, padHalf - 2, 35, spacing, .9, .22))

  // Passenger safety markings: a keep-clear band around the return terminal
  // canopy and a boarding stand line ahead of the arrival pose.
  const k = KEEP_CLEAR
  for (const sign of [-1, 1]) {
    parts.push(part("safety", k.x, k.z + sign * k.depth_m / 2, k.width_m, .5))
    parts.push(part("safety", k.x + sign * k.width_m / 2, k.z, .5, k.depth_m))
  }
  parts.push(part("safety", 0, BOARDING_Z, 12, .4))

  // Single painted settlement designation. The text reuses the established
  // settlement identity; no new facility name or identifier is introduced.
  parts.push(part("designation", DESIGNATION.x, DESIGNATION.z,
    DESIGNATION.width_m, DESIGNATION.depth_m, {text: DESIGNATION.text}))

  // Low-profile edge markers on all four pad edges.
  const lightStep = lowPower ? 28 : 14
  const edge = padHalf - 1.5
  for (let offset = -edge + 5; offset <= edge - 5 + 1e-9; offset += lightStep) {
    const v = Number(offset.toFixed(6))
    parts.push(part("edge_light", v, -edge, .55, .55))
    parts.push(part("edge_light", v, edge, .55, .55))
    parts.push(part("edge_light", -edge, v, .55, .55))
    parts.push(part("edge_light", edge, v, .55, .55))
  }
  return parts
}

/**
 * Group parts that share a role and exact dimensions so the renderer can draw
 * the repeated dressing as one instanced mesh instead of dozens of draws.
 */
export function padInstanceGroups(parts, minimum = 4) {
  const groups = new Map()
  const single = []
  for (const p of parts) {
    if (p.text) {
      single.push(p)
      continue
    }
    const key = [p.role, p.width_m, p.height_m, p.depth_m, p.color, p.material, p.basic].join("|")
    if (!groups.has(key)) groups.set(key, [])
    groups.get(key).push(p)
  }
  const instanced = []
  for (const members of groups.values()) {
    if (members.length >= minimum) instanced.push(members)
    else single.push(...members)
  }
  return {instanced, single}
}

// Surface material role for the existing site approach parts, so pedestrian
// paving reads as concrete and the restricted freight apron reads as asphalt.
export function siteSurfaceMaterial(role) {
  if (role === "paving") return "concrete"
  if (role === "restricted_apron") return "asphalt"
  return null
}
