import {REQUIRED_EARTH_ID} from "./world_assets.mjs"

// Pinned EQG only. Each pair of closed sliding leaves consists of two
// double-sided boxes. Keep the frame, threshold, signs and all other doors.
// Measurements match Core.World.GatewayBuildings in east/up/south metres.
const entries = new Map([
  // material, centre X, front Z, back Z, half width, top Y
  [13, [-15.3175, -11.295, -11.425, 0.97, 2.79]],  // Shuttle Terminal
  [31, [11.0605, -11.2905, -11.4105, 1.35, 3.84]], // Freight Depot
  [43, [-18, 20.7245, 20.5945, 0.97, 2.79]],       // Inspection Office
  [93, [11.0605, -38.336, -38.466, 0.97, 2.79]],   // Research Facility
])

const near = (v,a,b) => Math.abs(v-a)<0.0001 || Math.abs(v-b)<0.0001

function corner(p, i, [x,front,back,width,top]){
  return near(Math.abs(p[i]-x),0,width) && near(p[i+1],0.2,top) && near(p[i+2],front,back)
}

export function openGatewayBuildings(mesh, sha){
  if ("eqg:"+sha !== REQUIRED_EARTH_ID) return
  const {positions,indices,triangleFlags} = mesh
  const panels = new Map()
  for (const {start,count,materialIndex} of mesh.groups){
    const entry = entries.get(materialIndex)
    if (!entry) continue
    const faces = panels.get(materialIndex) ?? []
    for (let i=start; i<start+count; i+=3){
      if (triangleFlags[i/3] === 65536 && corner(positions,indices[i]*3,entry) &&
          corner(positions,indices[i+1]*3,entry) && corner(positions,indices[i+2]*3,entry)) {
        faces.push(i)
      }
    }
    panels.set(materialIndex,faces)
  }
  if (panels.size!==entries.size || [...panels.values()].some(faces=>faces.length!==48)){
    throw Error("Continental Gateway entrance geometry mismatch")
  }
  // Edit the decoded copy before both collision and rendering. Preserve the
  // index offsets used for material groups and live vegetation clearing.
  for (const faces of panels.values()) for (const i of faces){
    triangleFlags[i/3] = 65537
    indices[i+1] = indices[i+2] = indices[i]
  }
}
