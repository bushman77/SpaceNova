// Presentation only: never predicts movement beyond a server-confirmed pose.
// Keep local corrections bounded; large changes snap (spawn/restore/teleport).
export function smoothCompiledPose(previous,target,elapsedMs){
  const valid=p=>p&&[p.x,p.z,p.y,p.yaw,p.pitch].every(Number.isFinite)
  if(!valid(target))return previous
  if(!valid(previous)||Math.hypot(target.x-previous.x,target.z-previous.z)>0.85||
    Math.abs(target.y-previous.y)>0.45)return {...target}
  const dt=Math.max(0,Math.min(100,Number.isFinite(elapsedMs)?elapsedMs:0))
  const blend=1-Math.exp(-dt/55),heightBlend=1-Math.exp(-dt/85)
  const angle=Math.atan2(Math.sin(target.yaw-previous.yaw),Math.cos(target.yaw-previous.yaw))
  return {x:previous.x+(target.x-previous.x)*blend,
    z:previous.z+(target.z-previous.z)*blend,
    y:previous.y+(target.y-previous.y)*heightBlend,
    yaw:previous.yaw+angle*blend,pitch:previous.pitch+(target.pitch-previous.pitch)*blend}
}
