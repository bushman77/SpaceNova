import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"

const office = "sol:surface:earth:continental_gateway:freight_office"

// Only low-profile flooring, overhead luminaires and details within the
// authoritative furniture footprints. Nothing else is a solid obstacle.
export function surfaceOfficeArt(input) {
  const boxes=surfaceStructureBoxes(input).filter(b=>b.facility_id===office)
  const roof=boxes.find(b=>b.kind==="roof")
  const counter=boxes.find(b=>b.kind==="counter")
  const workstation=boxes.find(b=>b.kind==="workstation")
  if(!roof || !counter || !workstation || roof.width_m!==20 || roof.depth_m!==30) return []
  const parts=[]
  const add=(role,x,z,base_m,width_m,depth_m,height_m,color,basic=false)=>
    parts.push({role,x,z,base_m,width_m,depth_m,height_m,color,basic})
  const floor=counter.base_m
  add("floor",roof.x,roof.z,floor,roof.width_m-.8,roof.depth_m-.8,.06,0x657577)
  // Thin inlaid guide along the central public aisle.
  for(const z of [roof.z-2.1,roof.z+2.1]){
    add("aisle",roof.x-3,z,floor+.06,12,.12,.018,0x83cfc3,true)
  }
  for(const z of [roof.z-8,roof.z+8]){
    add("light_housing",roof.x,z,roof.base_m-.35,12,1.2,.35,0x35494c)
    add("light_strip",roof.x,z,roof.base_m-.4,11.6,.9,.05,0xf3f8e8,true)
  }
  for(const b of [counter,workstation]){
    const top=b.base_m+b.height_m
    add("desktop",b.x,b.z,top,b.width_m,b.depth_m,.18,0xb2bfc0)
    // Thin accent on the public-facing side, wholly inside the base.
    add("desk_accent",b.x-b.width_m/2+.06,b.z,b.base_m+b.height_m*.7,.12,b.depth_m-.2,.25,0x68bcb3,true)
    const width=Math.min(b.width_m*.55,2.0), depth=Math.min(b.depth_m*.55,3.0)
    add("terminal_base",b.x,b.z,top+.18,width,depth,.35,0x26363c)
    add("terminal_screen",b.x+width*.15,b.z,top+.53,.3,depth*.85,1.9,0x4b9c9f,true)
  }
  return parts
}
