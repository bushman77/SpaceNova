import {storey} from "./storeys.mjs"
// Shared desktop/controller interaction selection. Choose exactly one target.
export function nearestGroundDoor(pose,boxes,reach=2.5) {
  if(pose?.room_id!=="earth_surface"||!Number.isFinite(pose.x)||!Number.isFinite(pose.z))return null
  let nearest=null,best=reach*reach
  for(const box of boxes||[]){
    if(box.kind!=="door"||typeof box.facility_id!=="string"||
      ![box.x,box.z,box.width_m,box.depth_m].every(Number.isFinite)||
      box.width_m<0||box.depth_m<0)continue
    const dx=Math.max(0,Math.abs(pose.x-box.x)-box.width_m/2)
    const dz=Math.max(0,Math.abs(pose.z-box.z)-box.depth_m/2)
    const distance=dx*dx+dz*dz
    if(distance<=best&&(!nearest||distance<best||box.facility_id<nearest.facility_id)){
      nearest=box;best=distance
    }
  }
  return nearest
}
// Approach from either side. Prefer the closest owned doorway in front.
export function nearestClaimDoor(pose,territories){
  if(!pose||![pose.x,pose.z,pose.yaw].every(Number.isFinite))return null
  let target=null,best=2.5
  const fx=Math.sin(pose.yaw),fz=-Math.cos(pose.yaw)
  for(const row of territories||[]){
    if(!row.owned)continue
    for(const p of row.pieces||[]){
      if(p.blueprint?.shape!=="doorway"||(p.level??0)!==storey(row,pose))continue
      const dx=p.x-pose.x,dz=p.z-pose.z,d=Math.hypot(dx,dz)
      if(d>best||dx*fx+dz*fz<d*.45)continue
      best=d
      target={claim_id:row.id,i:p.i,j:p.j,socket:p.socket,...(p.level?{level:p.level}:{}),open:p.open!==false}
    }
  }
  return target
}

export function dispatchGroundInteraction({npc,door,talk,openDoor,gather}){
  if(npc){talk(npc);return true}
  if(door){openDoor(door);return true}
  return Boolean(gather?.())
}
