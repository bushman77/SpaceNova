// Exterior electrical control panels for the Continental Gateway facilities.
//
// One panel per building, mounted on a service wall derived from the
// authoritative commissioned boxes. Nothing here creates or alters a collider:
// each panel is placed so its whole footprint lies inside the band the server
// already keeps clear around that wall, so it can never block a route, an
// entrance or the shuttle approach.
import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"

const prefix = "sol:surface:earth:continental_gateway:"

// Mirrors @pilot_radius_m in Core.World.SurfaceStructures. The server expands
// every wall by this much before testing a walking step, so the pilot centre
// can never come closer than this to a wall face.
export const PILOT_RADIUS_M = 1.5

// Measured from the owner's Blender inspection of utility_box_01.
export const SOURCE_MODEL_M = Object.freeze({width: 0.52, depth: 0.432, height: 1.1203})

// Depth is the binding constraint: a panel projecting further than the pilot
// radius would reach past the closest the avatar can stand to the wall and
// read as pass-through. Width and height follow the source model's own
// proportions from that depth, so the prop is never visibly stretched.
const PANEL_DEPTH_M = 1.4
const FIT = PANEL_DEPTH_M / SOURCE_MODEL_M.depth
export const PANEL = Object.freeze({
  width_m: Number((SOURCE_MODEL_M.width * FIT).toFixed(3)),
  depth_m: PANEL_DEPTH_M,
  height_m: Number((SOURCE_MODEL_M.height * FIT).toFixed(3)),
  // Clears the painted plinth the facade pass puts at 0.1-1.9 and sits below
  // the cladding band, putting the panel centre near chest height.
  base_m: 2.6,
})

// Clearance from the depot's sealed loading shutter, whose half width the
// facade pass derives the same way from the wall span.
const SHUTTER_CLEARANCE_M = 6

const PLACEMENTS = {
  [prefix + "shuttle_terminal"]: {
    wall: "flank", inset_m: 5,
    placement: "north flank wall, 5 units in from the pad-facing corner",
    reason: "the east face is the public passenger entrance",
  },
  [prefix + "freight_depot"]: {
    wall: "loading",
    placement: "pad-facing loading wall, clear of the sealed shutter",
    reason: "service side of a closed industrial building",
  },
  [prefix + "freight_office"]: {
    wall: "flank", inset_m: 5,
    placement: "north flank wall, 5 units in from the pad-facing corner",
    reason: "the west face is the public office entrance",
  },
}

const alongX = box => box.width_m > box.depth_m

/**
 * Place one control panel per commissioned facility.
 *
 * Returns nothing for a facility that is not commissioned, so an empty or
 * malformed layout can never leave a panel floating in open ground.
 */
export function utilityPanelPlan(input) {
  const boxes = surfaceStructureBoxes(input)
  const panels = []
  for (const [facility_id, spec] of Object.entries(PLACEMENTS)) {
    const facility = boxes.filter(b => b.facility_id === facility_id)
    const roof = facility.find(b => b.kind === "roof")
    const walls = facility.filter(b => b.kind === "wall")
    if (!roof || walls.length < 3) continue
    // Direction from the building toward the arrival pad at the origin.
    const outward = roof.x === 0 ? 0 : -Math.sign(roof.x)
    if (outward === 0) continue

    let wall, x, z, yaw
    if (spec.wall === "flank") {
      // The flank is the long wall on the north side; north is negative Z.
      const flanks = walls.filter(alongX)
      if (!flanks.length) continue
      wall = flanks.reduce((a, b) => (b.z < a.z ? b : a))
      if (wall.width_m < spec.inset_m * 2) continue
      const nearEnd = wall.x + outward * wall.width_m / 2
      x = nearEnd - outward * spec.inset_m
      z = wall.z - wall.depth_m / 2 - PANEL.depth_m / 2
      yaw = Math.PI
    } else {
      // The loading wall is the pad-facing long wall running along Z.
      const faces = walls.filter(b => !alongX(b))
      if (!faces.length) continue
      wall = faces.reduce((a, b) => (Math.abs(b.x) < Math.abs(a.x) ? b : a))
      // Same derivation the facade pass uses for the shutter it draws here.
      const shutterHalf = Math.min(16, wall.depth_m * 0.48) / 2
      const offset = shutterHalf + SHUTTER_CLEARANCE_M
      if (offset + PANEL.width_m / 2 > wall.depth_m / 2) continue
      x = wall.x + outward * (wall.width_m / 2 + PANEL.depth_m / 2)
      z = wall.z + offset
      yaw = outward < 0 ? -Math.PI / 2 : Math.PI / 2
    }

    const panel = {
      facility_id, x, z, yaw,
      base_m: wall.base_m + PANEL.base_m,
      width_m: PANEL.width_m,
      depth_m: PANEL.depth_m,
      height_m: PANEL.height_m,
      placement: spec.placement,
      reason: spec.reason,
      wall: {x: wall.x, z: wall.z, width_m: wall.width_m, depth_m: wall.depth_m},
    }
    // Refuse any placement that would reach outside the band the server
    // already keeps clear, rather than quietly introducing pass-through.
    if (!withinClearedBand(panel)) continue
    panels.push(panel)
  }
  return panels
}

/**
 * World-aligned half extents of a mounted panel.
 *
 * Yaw is always a quarter turn here: a panel on a wall running along Z
 * presents its depth across X and its width along Z, and the containment
 * check is wrong if it assumes otherwise.
 */
export function panelHalfExtents(panel) {
  const turned = Math.abs(Math.sin(panel.yaw)) > 0.5
  return turned
    ? [panel.depth_m / 2, panel.width_m / 2]
    : [panel.width_m / 2, panel.depth_m / 2]
}

/**
 * Is the panel's whole footprint inside the wall's swept-collision envelope?
 *
 * The server expands the wall rectangle by the pilot radius on both axes and
 * blocks any step that touches it. A panel contained in that band occupies
 * space the avatar already cannot enter, so it needs no collider of its own
 * and cannot regress traversal.
 */
export function withinClearedBand(panel, radius = PILOT_RADIUS_M) {
  const w = panel.wall
  if (!w) return false
  const [halfX, halfZ] = panelHalfExtents(panel)
  const footprint = [
    [panel.x - halfX, panel.x + halfX],
    [panel.z - halfZ, panel.z + halfZ],
  ]
  const envelope = [
    [w.x - w.width_m / 2 - radius, w.x + w.width_m / 2 + radius],
    [w.z - w.depth_m / 2 - radius, w.z + w.depth_m / 2 + radius],
  ]
  return footprint.every(([low, high], axis) =>
    low >= envelope[axis][0] - 1e-9 && high <= envelope[axis][1] + 1e-9)
}
