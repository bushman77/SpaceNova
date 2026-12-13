import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"

const prefix="sol:surface:earth:continental_gateway:"
const known={
  [prefix+"shuttle_terminal"]:{label:"SHUTTLE TERMINAL",restricted:false},
  [prefix+"freight_depot"]:{label:"FREIGHT DEPOT",restricted:true},
  [prefix+"freight_office"]:{label:"INSPECTION OFFICE",restricted:false}
}

// Map only commissioned facilities whose public geometry actually exists.
// Roofs define the surveyed footprint; decorative meshes and future plans
// never create navigable landmarks.
export function atlasFacilities(input){
  const found=new Map()
  for(const b of surfaceStructureBoxes(input)){
    if(b.kind!=="roof"||!Object.hasOwn(known,b.facility_id)||found.has(b.facility_id))continue
    found.set(b.facility_id,{id:b.facility_id,...known[b.facility_id],
      x:b.x,z:b.z,width:b.width_m,depth:b.depth_m})
  }
  return [...found.values()]
}
