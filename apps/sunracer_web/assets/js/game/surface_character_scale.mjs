// Presentation-only conversion for human-scale AI3D surface scenes.
import {terrainHeight} from "./earth_terrain.mjs"

export const SURFACE_FLOOR_Y = -4.75
export const SURFACE_CHARACTER_HEIGHT = 1.8
export const SURFACE_EYE_HEIGHT = 1.7

// Original procedural attendant extremities: leg bottom and hair top.
const ATTENDANT_MIN = -4.675
const ATTENDANT_MAX = 4.93
export const ATTENDANT_SCALE = SURFACE_CHARACTER_HEIGHT / (ATTENDANT_MAX - ATTENDANT_MIN)
export const PILOT_MIN = -4.72
export const PILOT_SCALE = SURFACE_CHARACTER_HEIGHT / (3.71 - PILOT_MIN)

export function surfaceCharacterFloor(x,z) {
  return SURFACE_FLOOR_Y + terrainHeight(x,z)
}

export function attendantPartPose(npc,dx,y,dz,humanScale,compiledFloor=null) {
  if(!humanScale) return {x:npc.x+dx,y,z:npc.z+dz,scale:1}
  const scale=ATTENDANT_SCALE
  return {x:npc.x+dx*scale,
    y:(compiledFloor??surfaceCharacterFloor(npc.x,npc.z))+(y-ATTENDANT_MIN)*scale,
    z:npc.z+dz*scale,scale}
}

export function fitImportedAttendant(model,humanScale,compiledFloor=null) {
  const scale=humanScale ? SURFACE_CHARACTER_HEIGHT/8.5 : 1
  model.scale.setScalar(scale)
  model.position.y=humanScale ?
    (compiledFloor??surfaceCharacterFloor(model.position.x,model.position.z)) : -4.65
}
