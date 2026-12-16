// Resource targeting uses the same metre-scale eye and deposit bounds as the server.
export const CUTTER_EYE_HEIGHT=1.7
export function viewDirection(pose){
  const pitch=pose.pitch,yaw=pose.yaw
  return {x:Math.sin(yaw)*Math.cos(pitch),y:Math.sin(pitch),z:-Math.cos(yaw)*Math.cos(pitch)}
}

// Intersect the centre ray with the inner volume of a server-approved deposit.
// This intentionally ignores the little loose stones and targets the nearest hit.
export function depositHit(node,pose,reach=4){
  if(node?.method!=="cut"||!pose||
     ![pose.x,pose.y,pose.z,pose.yaw,pose.pitch,node.x,node.y,node.z,node.target_height,node.target_radius].every(Number.isFinite))return null
  const dx=node.x-pose.x,dy=node.y+node.target_height-pose.y-CUTTER_EYE_HEIGHT,dz=node.z-pose.z
  const horizontal=Math.hypot(dx,dz)
  if(horizontal<.5||horizontal>reach||node.target_radius<=0)return null
  const direction=viewDirection(pose)
  const t=dx*direction.x+dy*direction.y+dz*direction.z
  const d2=dx*dx+dy*dy+dz*dz-t*t
  if(t<=0||d2>node.target_radius*node.target_radius)return null
  const distance=t-Math.sqrt(Math.max(0,node.target_radius*node.target_radius-d2))
  if(distance<=0)return null
  return {distance,x:pose.x+direction.x*distance,
    y:pose.y+CUTTER_EYE_HEIGHT+direction.y*distance,z:pose.z+direction.z*distance}
}
export function aimedMineral(nodes,pose,reach=4){
  let target=null,best=Infinity
  for(const node of nodes){
    const hit=depositHit(node,pose,reach)
    if(hit&&hit.distance<best){best=hit.distance;target=node}
  }
  return target
}
export const sameDeposit=(a,b)=>Boolean(a&&b&&a.id===b.id&&a.generation===b.generation)

// A held fire control is independent of target acquisition. Multiple input
// sources may overlap; releasing one does not cancel another.
export class CutterTrigger {
  constructor(){this.sources=new Set()}
  hold(source){this.sources.add(source)}
  release(source){this.sources.delete(source)}
  clear(){this.sources.clear()}
  get held(){return this.sources.size>0}
}
export function miningTransition(current,target,firing){
  if(current&&!firing)return "cancel"
  if(current&&!sameDeposit(current,target))return target?"replace":"cancel"
  if(!current&&firing&&target)return "start"
  return current?"keep":"idle"
}
export function cutterBeamEnd(pose,hit,reach=4){
  if(hit)return hit
  if(!pose||![pose.x,pose.y,pose.z,pose.yaw,pose.pitch].every(Number.isFinite))return null
  const direction=viewDirection(pose)
  return {x:pose.x+direction.x*reach,y:pose.y+CUTTER_EYE_HEIGHT+direction.y*reach,z:pose.z+direction.z*reach}
}
