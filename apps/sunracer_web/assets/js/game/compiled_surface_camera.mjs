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


// Play each newly received authoritative pose over the observed arrival
// interval. Unlike exponential chasing, constant-speed motion does not
// repeatedly accelerate and brake at every snapshot. Never extrapolate.
export class CompiledPosePlayback {
  constructor(){this.reset()}
  reset(){this.from=null;this.target=null;this.started=0;this.duration=100;this.lastArrival=null;this.interval=100;this.samples=0;this.maxGap=0}
  sample(now){
    if(!this.target)return null
    const a=this.from,b=this.target,t=Math.max(0,Math.min(1,(now-this.started)/this.duration))
    const angle=Math.atan2(Math.sin(b.yaw-a.yaw),Math.cos(b.yaw-a.yaw))
    return {x:a.x+(b.x-a.x)*t,z:a.z+(b.z-a.z)*t,y:a.y+(b.y-a.y)*t,yaw:a.yaw+angle*t,pitch:a.pitch+(b.pitch-a.pitch)*t}
  }
  receive(target,now){
    if(!target||![target.x,target.z,target.y,target.yaw,target.pitch,now].every(Number.isFinite))return
    const previous=this.sample(now)
    const gap=this.lastArrival===null?100:now-this.lastArrival
    this.lastArrival=now
    if(gap>0){this.samples++;this.maxGap=Math.max(this.maxGap,gap);this.interval=.65*this.interval+.35*Math.min(500,Math.max(20,gap))}
    const old=this.target
    const distance=old?Math.hypot(target.x-old.x,target.z-old.z):Infinity
    // Teleports and reconnect corrections do not interpolate across the map.
    if(!previous||distance>Math.max(2,4.0*gap/1000+.6)||Math.abs(target.y-previous.y)>.45){
      this.from={...target};this.target={...target};this.started=now;return
    }
    // Identical poses still measure cadence, but don't restart a segment.
    if(old.x===target.x&&old.z===target.z&&old.y===target.y&&old.yaw===target.yaw&&old.pitch===target.pitch)return
    this.from=previous;this.target={...target};this.started=now
    this.duration=Math.max(50,Math.min(500,Math.max(this.interval,gap*.85)))
  }
}
