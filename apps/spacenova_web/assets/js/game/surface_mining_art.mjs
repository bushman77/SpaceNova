// Deterministic mineral art, independent of resource rules and WebGL.
export function visualHash(id) {
  let seed=2166136261
  for(const c of String(id)) seed=Math.imul(seed^c.charCodeAt(0),16777619)
  return seed>>>0
}
const clamp=(n,min=0,max=1)=>Math.max(min,Math.min(max,n))
const mix=(a,b,t)=>a+(b-a)*t
const smooth=t=>t*t*(3-2*t)
function hash(x,y,z,seed) {
  let n=(seed^Math.imul(x,374761393)^Math.imul(y,668265263)^Math.imul(z,1442695041))|0
  n=Math.imul(n^(n>>>13),1274126177)
  return ((n^(n>>>16))>>>0)/4294967295
}
export function mineralNoise(x,y,z,seed,period=0) {
  const ix=Math.floor(x),iy=Math.floor(y),iz=Math.floor(z)
  const a=smooth(x-ix),b=smooth(y-iy),c=smooth(z-iz)
  const wrap=i=>period?((i%period)+period)%period:i
  const h=(dx,dy,dz)=>hash(wrap(ix+dx),wrap(iy+dy),wrap(iz+dz),seed)
  return mix(mix(mix(h(0,0,0),h(1,0,0),a),mix(h(0,1,0),h(1,1,0),a),b),
    mix(mix(h(0,0,1),h(1,0,1),a),mix(h(0,1,1),h(1,1,1),a),b),c)
}

// Sample coherent irregular rock in 3D so duplicated mesh vertices agree.
// The envelope remains metre-scale, with its lower portion buried in terrain.
export function rockSample(x,y,z,seed,iron=false) {
  const n=(frequency,salt)=>mineralNoise(x*frequency,y*frequency,z*frequency,seed^salt)
  const broad=n(1.65,0x8a3),fold=n(3.6,0x19ad),fine=n(9.2,0x2f77)
  const r=.98+(broad-.5)*.34+(fold-.5)*.15+(fine-.5)*.065
  const top=y*r
  const point=[x*r*.94+.08*y, Math.min(top*.87,.70+(fold-.5)*.12),z*r*.89-.075*y]
  const cloud=n(3.2,0x5e4), strata=n(7.5,0xa21)
  const vein=Math.pow(1-Math.abs(Math.sin((x*.64+y*.81+z*.39)*12+cloud*4.8)),8)
  const rust=iron?clamp((vein*.78+strata*.60-.32)*1.55):0
  const value=clamp(.39+cloud*.33+(strata-.5)*.16+(iron?-.12:vein*.06),.23,.79)
  return {point,color:iron?
    [mix(value*.80,.47,rust),mix(value*.84,.18,rust),mix(value*.88,.08,rust)]:
    [value*1.055,value*1.015,value*.97]}
}

// Periodic fine grain for the shared albedo and relief maps; no external
// textures, canvas, or random state needed.
export function mineralTile(size=192) {
  const color=new Uint8Array(size*size*4),bump=new Uint8Array(color.length)
  for(let j=0;j<size;j++)for(let i=0;i<size;i++){
    const u=i/size,v=j/size
    const n=(p,s)=>mineralNoise(u*p,v*p,0,s,p)
    const cloud=n(6,2214),crystal=n(32,727),micro=n(96,639)
    const fleck=hash(i,j,0,8987)
    const dark=crystal<.28?.72:1
    const grain=clamp((.68+cloud*.22+(micro-.5)*.17)*dark+(fleck>.96?.15:0))
    const relief=clamp(.43+(crystal-.5)*.52+(micro-.5)*.22+(fleck-.5)*.12)
    const k=(j*size+i)*4
    color[k]=Math.round(grain*255);color[k+1]=Math.round(grain*252);color[k+2]=Math.round(grain*248);color[k+3]=255
    bump[k]=bump[k+1]=bump[k+2]=Math.round(relief*255);bump[k+3]=255
  }
  return {color,bump}
}

// A fixed pool of sparks. Time is in seconds, and no emitted particle
// accumulates unbounded simulation state when a frame is skipped.
export function sparkSample(index,time) {
  const period=.18+hash(index,1,0,7)*.27
  const birth=hash(index,2,0,7)*period
  const phase=((time+birth)%period+period)%period
  const cycle=Math.floor((time+birth)/period)
  const angle=hash(index,cycle,3,7)*Math.PI*2
  const spread=.45+hash(index,cycle,4,9)*1.4
  const speed=.9+hash(index,cycle,5,9)*1.85
  return {age:phase,lifetime:period,angle,spread,speed,brightness:Math.max(0,1-phase/period)}
}
export function fragmentSample(seed,index) {
  const angle=hash(index,0,0,seed)*Math.PI*2
  const speed=.48+hash(index,1,0,seed)*1.3
  return {x:Math.cos(angle)*speed,z:Math.sin(angle)*speed,y:.65+hash(index,2,0,seed)*1.6,
    size:.045+hash(index,3,0,seed)*.10,rotation:hash(index,4,0,seed)*Math.PI*2}
}
