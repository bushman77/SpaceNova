// Restored objects are horizontally solid, matching Core. No model-derived
// collision, stacking or client-owned transform authority.
import {claimBounds,validPlot,contains,PROTECTED,TERRITORY_HALF} from "./territorial_claim.mjs"
import {claimSurfaces,tileBounds,tileKey,sameBounds,adjacent} from "./construction_grid.mjs"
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
      const f=row.foundation
      if(f!=null){
        const expectedFoundation={min_x:row.x-1,max_x:row.x+1,min_z:row.z-1,max_z:row.z+1}
        if(!validBounds(f.bounds,TERRITORY_HALF)||!contains(t,f.bounds)||f.thickness_m!==.25||
           !Number.isFinite(f.top_y)||f.top_y<row.y+.015||f.top_y>row.y+.26||
           Object.keys(expectedFoundation).some(k=>Math.abs(f.bounds[k]-expectedFoundation[k])>1e-6))
          throw Error("Invalid claim foundation")
      }
      const tiles=row.foundation_tiles??[]
      if(!Array.isArray(tiles)||tiles.length>24||(!f&&tiles.length))throw Error("Invalid foundation grid")
      const tileIds=new Set(["0:0"])
      for(const tile of tiles){
        const {i,j}=tile,key=tileKey(i,j)
        if(!Number.isInteger(i)||!Number.isInteger(j)||Math.abs(i)>2||Math.abs(j)>2||
           tileIds.has(key)||tile.thickness_m!==.25||tile.top_y!==f.top_y||
           !sameBounds(tile.bounds,tileBounds(row.x+2*i,row.z+2*j))||!contains(t,tile.bounds))
          throw Error("Invalid foundation tile")
        tileIds.add(key)
      }
      let pending=tiles.slice(),connected=[{i:0,j:0}]
      while(pending.length){
        const next=pending.filter(tile=>adjacent(tile,connected))
        if(!next.length)throw Error("Disconnected foundation grid")
        connected.push(...next);pending=pending.filter(tile=>!next.includes(tile))
      }
      plots.push(t)
    }
    ids.add(row.id);bounds.push(row.bounds)
  }
  return snapshot
}
export function withEquipmentCollision(world,snapshot){
  const bounds=snapshot.instances.map(row=>({...row.bounds}))
  const foundations=snapshot.instances.filter(row=>row.kind==="territorial_claim").flatMap(claimSurfaces)
  const placementBounds=[...bounds,...foundations.map(f=>({...f.bounds})),...snapshot.protected_bounds.map(b=>({...b}))]
  function support(x,z){
    return foundations.find(f=>x>=f.bounds.min_x&&x<=f.bounds.max_x&&z>=f.bounds.min_z&&z<=f.bounds.max_z)
  }
  function ground(x,z){
    const terrain=world.ground(x,z),f=support(x,z)
    return Number.isFinite(terrain)&&f?Math.max(terrain,f.top_y):terrain
  }
  function clear(x,z,nx,nz){
    const swept={min_x:Math.min(x,nx)-RADIUS,max_x:Math.max(x,nx)+RADIUS,
      min_z:Math.min(z,nz)-RADIUS,max_z:Math.max(z,nz)+RADIUS}
    return !bounds.some(b=>overlaps(b,swept))
  }
  return {
    ground,terrainGround:world.ground,clearBox:world.clearBox,placementBounds,
    territories:snapshot.instances.filter(row=>row.kind==="territorial_claim"),
    step(x,z,nx,nz){
      if(!clear(x,z,nx,nz))return null
      if(!support(x,z)&&!support(nx,nz))return world.step(x,z,nx,nz)
      const y=ground(x,z),ny=ground(nx,nz)
      return Number.isFinite(y)&&Number.isFinite(ny)&&Math.abs(ny-y)<=.30&&
        world.clearBox(Math.min(x,nx)-RADIUS,Math.max(x,nx)+RADIUS,Math.min(z,nz)-RADIUS,Math.max(z,nz)+RADIUS,
          Math.min(y,ny)+.22,Math.max(y,ny)+1.8)?ny:null
    },
  }
}
