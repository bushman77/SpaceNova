// Restored objects are horizontally solid, matching Core. No model-derived
// collision, stacking or client-owned transform authority.
import {claimBounds,validPlot,contains,PROTECTED,TERRITORY_HALF} from "./territorial_claim.mjs"
const LIMIT=512,RADIUS=.30
const digest=s=>typeof s==="string"&&/^[a-f0-9]{64}$/.test(s)
export function validBounds(b,half=60){
  return b&&[b.min_x,b.max_x,b.min_z,b.max_z].every(Number.isFinite)&&
    b.min_x>=-half&&b.max_x<=half&&b.min_z>=-half&&b.max_z<=half&&
    b.min_x<b.max_x&&b.min_z<b.max_z
}
export function overlaps(a,b){
  return a.min_x<=b.max_x&&a.max_x>=b.min_x&&a.min_z<=b.max_z&&a.max_z>=b.min_z
}
export function validateEquipmentSnapshot(snapshot,revision){
  if(snapshot?.surface_revision!==revision||!Array.isArray(snapshot.instances)||
     snapshot.instances.length>LIMIT||!Array.isArray(snapshot.protected_bounds)||
     snapshot.protected_bounds.length>LIMIT||!snapshot.protected_bounds.every(b=>validBounds(b)))
    throw Error("Invalid equipment snapshot")
  const ids=new Set(),bounds=[],plots=[]
  for(const row of snapshot.instances){
    const claim=row?.kind==="territorial_claim"
    if(!row||typeof row.id!=="string"||!row.id||ids.has(row.id)||
       (!claim&&(!digest(row.model_sha256)||!digest(row.manifest_sha256)))||
       ![row.x,row.y,row.z,row.yaw].every(Number.isFinite)||
       (!claim&&Math.abs(row.y)>.2)||Math.abs(row.yaw)>Math.PI||!validBounds(row.bounds,claim?TERRITORY_HALF:60)||
       Math.abs((row.bounds.min_x+row.bounds.max_x)/2-row.x)>1e-6||
       Math.abs((row.bounds.min_z+row.bounds.max_z)/2-row.z)>1e-6||
       bounds.some(b=>overlaps(b,row.bounds))||snapshot.protected_bounds.some(b=>overlaps(b,row.bounds)))
      throw Error("Invalid restored equipment instance")
    if(claim){
      const t=row.territory,expected=claimBounds(row.x,row.z)
      const extent=.4*(Math.abs(Math.cos(row.yaw))+Math.abs(Math.sin(row.yaw)))
      if(!validPlot(t)||row.height_m!==1.2||typeof row.owned!=="boolean"||
        Object.keys(expected).some(k=>Math.abs(t[k]-expected[k])>1e-6)||
        Math.abs(row.bounds.max_x-row.x-extent)>1e-6||Math.abs(row.bounds.max_z-row.z-extent)>1e-6||
        !contains(t,row.bounds)||overlaps(t,PROTECTED)||plots.some(p=>overlaps(p,t)))
        throw Error("Invalid territorial claim")
      plots.push(t)
    }
    ids.add(row.id);bounds.push(row.bounds)
  }
  return snapshot
}
export function withEquipmentCollision(world,snapshot){
  const bounds=snapshot.instances.map(row=>({...row.bounds}))
  const placementBounds=[...bounds,...snapshot.protected_bounds.map(b=>({...b}))]
  function clear(x,z,nx,nz){
    const swept={min_x:Math.min(x,nx)-RADIUS,max_x:Math.max(x,nx)+RADIUS,
      min_z:Math.min(z,nz)-RADIUS,max_z:Math.max(z,nz)+RADIUS}
    return !bounds.some(b=>overlaps(b,swept))
  }
  return {
    ground:world.ground,clearBox:world.clearBox,placementBounds,
    territories:snapshot.instances.filter(row=>row.kind==="territorial_claim"),
    step(x,z,nx,nz){return clear(x,z,nx,nz)?world.step(x,z,nx,nz):null},
  }
}
