// Visual interpolation only. A server fraction is the maximum information
// available; never predict an opening beyond the latest authoritative sample.
export function doorSample(state,target,now){
  if(!Number.isFinite(target)||target<0||target>1)return state
  if(!state)return {from:target,to:target,start:now,duration:0,last:now}
  if(target===state.to)return state
  const current=doorFraction(state,now)
  // Adapt to the actual snapshot cadence, capped to avoid prolonged lag.
  const duration=Math.max(16,Math.min(120,now-state.last))
  return {from:current,to:target,start:now,duration,last:now}
}

export function doorFraction(state,now){
  if(!state.duration)return state.to
  const t=Math.max(0,Math.min(1,(now-state.start)/state.duration))
  return state.from+(state.to-state.from)*t
}
