// Public presentation-only boxes. Reject invalid layouts in their entirety;
// never forward arbitrary nested server fields through the local SBS relay.
const numeric = ["x", "z", "base_m", "width_m", "depth_m", "height_m"]
export function surfaceStructureBoxes(input) {
  if (!Array.isArray(input) || input.length > 64) return []
  const result = []
  for (const box of input) {
    if (!box || !["wall", "roof", "counter", "workstation", "door"].includes(box.kind) ||
        !numeric.every(key => Number.isFinite(box[key])) ||
        Math.abs(box.x) > 8000 || Math.abs(box.z) > 8000 ||
        Math.abs(box.base_m) > 100000 ||
        !["width_m", "depth_m", "height_m"].every(key => box[key] > 0 && box[key] <= 200)) return []
    const picked = {kind: box.kind}
    if (typeof box.facility_id === "string" && box.facility_id.length <= 96 &&
        /^sol:surface:earth:[a-z0-9_]+:[a-z0-9_]+$/.test(box.facility_id)) {
      picked.facility_id = box.facility_id
    }
    if (box.kind === "door") {
      if (!picked.facility_id || !/^sol:surface:earth:ai3dauto_[0-9a-f]{16}:[a-z_]+$/.test(picked.facility_id) ||
          !Number.isFinite(box.door_fraction) || box.door_fraction < 0 || box.door_fraction > 1) return []
      picked.door_fraction = box.door_fraction
    }
    for (const key of numeric) picked[key] = box[key]
    result.push(picked)
  }
  return result
}

// Presentation-only safeguard: never blend a surface camera through a wall or solid furniture.
// The server remains the sole authority for movement and the final pose.
export function surfaceCameraSegmentClear(input, x0, z0, x1, z1) {
  const radius = 1.5
  const interval = (origin, delta, low, high) => {
    if (delta === 0) return origin >= low && origin <= high ? [0,1] : null
    const a = (low-origin)/delta, b = (high-origin)/delta
    return [Math.min(a,b),Math.max(a,b)]
  }
  return surfaceStructureBoxes(input).filter(b => b.kind !== "roof" && !(b.kind === "door" && b.door_fraction === 1)).every(b => {
    const x = interval(x0,x1-x0,b.x-b.width_m/2-radius,b.x+b.width_m/2+radius)
    const z = interval(z0,z1-z0,b.z-b.depth_m/2-radius,b.z+b.depth_m/2+radius)
    return !x || !z || Math.max(0,x[0],z[0]) > Math.min(1,x[1],z[1])
  })
}
