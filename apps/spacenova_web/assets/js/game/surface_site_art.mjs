import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"

// Arrival-local painted and paved surfaces only. The commissioned walls
// remain authoritative; no bollards, crates, curbs or new collision shapes.
const prefix = "sol:surface:earth:continental_gateway:"
const padEdge = 42
const styles = {
  [prefix+"shuttle_terminal"]: {side:1, color:0x65d9ec, public:true},
  [prefix+"freight_office"]: {side:-1, color:0x86d9c6, public:true},
  [prefix+"freight_depot"]: {side:-1, color:0xe8b65e, public:false},
}
const EPS = 1e-6

export function surfaceSitePlan(input) {
  const boxes = surfaceStructureBoxes(input), parts = []
  for (const [id, style] of Object.entries(styles)) {
    const facility = boxes.filter(b => b.facility_id === id)
    const roofs = facility.filter(b => b.kind === "roof")
    if (roofs.length !== 1) continue
    const roof = roofs[0]
    const frontX = roof.x + style.side*roof.width_m/2
    const padX = -style.side*padEdge
    const distance = Math.abs(frontX-padX)
    // This pass is specific to the verified flat arrival pad surroundings.
    if (Math.sign(frontX) !== -style.side || Math.abs(frontX) <= padEdge ||
        Math.abs(frontX) > 70 || distance > 28 ||
        Math.abs(roof.z)+roof.depth_m/2 > 70) continue
    const front = facility.filter(b => b.kind === "wall" &&
      Math.abs(b.x+style.side*b.width_m/2-frontX)<EPS &&
      b.width_m<=1 && b.depth_m>=1 && Math.abs(b.base_m)<EPS)
      .sort((a,b)=>a.z-b.z)
    const add = (role,x,z,width,depth,y,height,color) =>
      parts.push({facility_id:id,role,x,z,width_m:width,depth_m:depth,
        base_m:y,height_m:height,color})
    if (style.public) {
      // A path exists only if two actual wall segments leave a usable gap.
      if (front.length !== 2) continue
      const low=front[0].z+front[0].depth_m/2
      const high=front[1].z-front[1].depth_m/2
      const gap=high-low
      if (gap<4 || gap>12 || low < -padEdge || high > padEdge) continue
      const z=(low+high)/2, width=gap-.4, x=(frontX+padX)/2
      add("paving",x,z,distance,width,0,.12,0x606e73)
      for (const sign of [-1,1]) {
        add("edge",x,z+sign*(width/2-.18),distance,.18,.12,.025,style.color)
      }
      for (let offset=1;offset<distance-.5;offset+=2) {
        add("guide",padX-style.side*offset,z,.75,.18,.12,.025,0xd6e4e6)
      }
    } else {
      // Restricted freight apron is painted across the pad-facing solid wall,
      // deliberately not presented as a public entrance or an opening.
      if (front.length !== 1) continue
      const wall=front[0], depth=wall.depth_m-2
      if (depth<4) continue
      const width=Math.min(3,distance-1), x=frontX+style.side*(width/2+.25)
      if (width<=0) continue
      add("restricted_apron",x,wall.z,width,depth,0,.12,0x4e595e)
      for (let z=wall.z-depth/2+.6;z<wall.z+depth/2-.4;z+=2.4) {
        add("hazard",x,z,width,.45,.12,.025,style.color)
      }
    }
  }
  return parts
}
