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
export function dispatchGroundInteraction({npc,door,talk,openDoor,gather}){
  if(npc){talk(npc);return true}
  if(door){openDoor(door);return true}
  return Boolean(gather?.())
}
