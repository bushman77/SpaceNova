// Visual floors derive from the same commissioned footprint and foundation
// as the walls. No new walkable area, collision, or terrain change.
import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"
import {facadeStyle} from "./surface_facade.mjs"

export function buildingFloorPlan(input) {
  const boxes = surfaceStructureBoxes(input)
  const floors = []
  const seen = new Set()
  for (const roof of boxes.filter(b => b.kind === "roof")) {
    const id = roof.facility_id
    if (!facadeStyle(id) || seen.has(id)) continue
    const walls = boxes.filter(b => b.facility_id === id && b.kind === "wall")
    if (walls.length < 3) continue
    const base = walls[0].base_m
    if (!walls.every(b => Math.abs(b.base_m-base) < 1e-6 &&
      Math.abs(b.base_m+b.height_m-roof.base_m) < 1e-6 &&
      Math.abs(b.x-roof.x)+b.width_m/2 <= roof.width_m/2+1e-6 &&
      Math.abs(b.z-roof.z)+b.depth_m/2 <= roof.depth_m/2+1e-6)) continue
    seen.add(id)
    // Extend under the walls to meet the exterior approach at the threshold.
    floors.push({facility_id:id, x:roof.x, z:roof.z, base_m:base,
      width_m:roof.width_m, depth_m:roof.depth_m, height_m:.06})
  }
  return floors
}
