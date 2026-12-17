// Match the server’s swept body checks and floor selection.
import {PITCH,STOREYS} from "./storeys.mjs"
import {gridRadius,claimBounds,validPlot,contains,PROTECTED,TERRITORY_HALF} from "./territorial_claim.mjs"
import {claimSurfaces,tileBounds,tileKey,sameBounds,adjacent} from "./construction_grid.mjs"
const LIMIT=512,RADIUS=.30
const inside=(a,b)=>a.min_x<=b.min_x+1e-6&&a.max_x>=b.max_x-1e-6&&a.min_z<=b.min_z+1e-6&&a.max_z>=b.max_z-1e-6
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
  if(snapshot.recovering!=null&&(!Array.isArray(snapshot.recovering)||
    snapshot.recovering.some(b=>!validBounds(b,TERRITORY_HALF))))throw Error("Invalid recovering footprint")
  const zones=snapshot.territory_protected_bounds
  if(zones!==undefined&&(!Array.isArray(zones)||zones.length>LIMIT||!zones.every(b=>validBounds(b,TERRITORY_HALF))))
    throw Error("Invalid settlement bounds")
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
      const t=row.territory,expected=claimBounds(row.x,row.z,row)
      const radius=gridRadius(row),capacity=(2*radius+1)**2
      const extent=.4*(Math.abs(Math.cos(row.yaw))+Math.abs(Math.sin(row.yaw)))
      if(!validPlot(t,row)||row.height_m!==1.2||typeof row.owned!=="boolean"||
        Object.keys(expected).some(k=>Math.abs(t[k]-expected[k])>1e-6)||
        Math.abs(row.bounds.max_x-row.x-extent)>1e-6||Math.abs(row.bounds.max_z-row.z-extent)>1e-6||
        !contains(t,row.bounds)||overlaps(t,PROTECTED)||zones?.some(b=>overlaps(t,b))||plots.some(p=>overlaps(p,t)))
        throw Error("Invalid territorial claim")
      const f=row.foundation
      if(f!=null){
        const expectedFoundation={min_x:row.x-1,max_x:row.x+1,min_z:row.z-1,max_z:row.z+1}
        if(!validBounds(f.bounds,TERRITORY_HALF)||!contains(t,f.bounds)||f.thickness_m!==2||
           !Number.isFinite(f.top_y)||f.top_y<row.y+.015||f.top_y>row.y+2.000001||
           Object.keys(expectedFoundation).some(k=>Math.abs(f.bounds[k]-expectedFoundation[k])>1e-6))
          throw Error("Invalid claim foundation")
      }
      const tiles=row.foundation_tiles??[]
      if(!Array.isArray(tiles)||tiles.length>=capacity||(!f&&tiles.length))throw Error("Invalid foundation grid")
      const tileIds=new Set(["0:0"])
      for(const tile of tiles){
        const {i,j}=tile,key=tileKey(i,j)
        if(!Number.isInteger(i)||!Number.isInteger(j)||Math.abs(i)>radius||Math.abs(j)>radius||
           tileIds.has(key)||![2,4,6].includes(tile.thickness_m)||tile.top_y!==f.top_y||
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
      const pieces=row.pieces??[],used=new Set()
      if(!Array.isArray(pieces)||pieces.length>STOREYS*7*capacity)throw Error("Invalid structure list")
      const decks=new Set(pieces.filter(p=>p.blueprint?.shape==="deck").map(p=>[p.i,p.j,(p.level??0)+1].join(":")))
      const flights=new Set(pieces.filter(p=>p.socket==="flight").map(p=>[p.i,p.j,p.level??0,p.dx,p.dz].join(":")))
      const floor=(i,j,l)=>l===0?tileIds.has(tileKey(i,j)):decks.has([i,j,l].join(":"))
      for(const p of pieces){
        const level=p.level??0,deck=p.blueprint?.shape==="deck",flight=p.socket==="flight"
        if(!Number.isInteger(level)||level<0||level>=STOREYS||
           ((deck||flight)&&level===STOREYS-1)|| (deck&&p.socket!=="roof")||
           (flight&&(p.blueprint?.shape!=="flight"||p.height!==PITCH||
             Math.abs(p.dx)+Math.abs(p.dz)!==1||!floor(p.i+p.dx,p.j+p.dz,level+1)||!floor(p.i-p.dx,p.j-p.dz,level)))||
           (p.socket!=="access"&&Math.abs(p.y-(f?.top_y+PITCH*level+(p.socket==="roof"?2.4:0)))>1e-5))
          throw Error("Invalid structure storey")
        const cell=tileKey(p.i,p.j),key=cell+":"+level+":"+p.socket
        if(!f||!Number.isInteger(p.i)||!Number.isInteger(p.j)||Math.abs(p.i)>radius||Math.abs(p.j)>radius||
          used.has(key)||!["edge0","edge1","edge2","edge3","floor","post","roof","access","flight"].includes(p.socket)||
          ![p.x,p.y,p.z,p.height,p.yaw,p.dx,p.dz].every(Number.isFinite)||p.height<=0||p.height>(flight?PITCH:2.4)||
          !validBounds(p.bounds,TERRITORY_HALF)||!inside(t,p.bounds)||!Array.isArray(p.solid)||p.solid.length>2||
          !p.solid.every(b=>validBounds(b,TERRITORY_HALF)&&inside(p.bounds,b))||
          (p.socket==="access"?level!==0||tileIds.has(cell)||!tileIds.has(tileKey(p.i+p.dx,p.j+p.dz)):
            !floor(p.i,p.j,level)&&!(flight&&flights.has([p.i,p.j,level-1,p.dx,p.dz].join(":")))))
          throw Error("Invalid installed structure")
        if(p.blueprint?.shape==="doorway"&&(
          (p.open!==undefined&&typeof p.open!=="boolean")||
          (p.open===false?p.solid.length!==1||!sameBounds(p.solid[0],p.bounds):p.solid.length!==2)))
          throw Error("Invalid door collision")
        used.add(key)
      }
      plots.push(t)
    }
    ids.add(row.id);bounds.push(row.bounds)
  }
  return snapshot
}
export function withEquipmentCollision(world,snapshot){
  const bounds=snapshot.instances.map(row=>row.foundation?
    {...row.bounds,bottom:row.foundation.top_y,top:row.foundation.top_y+1.2}:{...row.bounds})
  const foundations=snapshot.instances.filter(row=>row.kind==="territorial_claim").flatMap(claimSurfaces)
  const pieces=snapshot.instances.flatMap(r=>r.pieces||[]),access=pieces.filter(p=>p.socket==="access")
  const placementBounds=[...bounds,...foundations.map(f=>({...f.bounds})),...snapshot.protected_bounds.map(b=>({...b}))]
  bounds.push(...pieces.flatMap(p=>p.solid.map(b=>({...b,bottom:p.y,top:p.y+p.height}))))
  const flights=pieces.filter(p=>p.socket==="flight")
  const decks=pieces.filter(p=>p.blueprint.shape==="deck")
  function support(x,z){
    const p=access.find(p=>Math.abs(x-p.x)<=1&&Math.abs(z-p.z)<=1)
    if(p){
      const t=(1+(x-p.x)*p.dx+(z-p.z)*p.dz)/2
      return {top_y:p.y+p.height*(p.blueprint.shape==="stairs"?Math.ceil(t*8)/8:t)}
    }
    return foundations.find(f=>x>=f.bounds.min_x&&x<=f.bounds.max_x&&z>=f.bounds.min_z&&z<=f.bounds.max_z)
  }
  function ground(x,z,previousY){
    const terrain=world.ground(x,z),f=support(x,z)
    if(!Number.isFinite(terrain)||!f)return terrain
    const reference=previousY??f.top_y
    const heights=[f.top_y]
    for(const p of decks){
      if(Math.abs(x-p.x)<=1&&Math.abs(z-p.z)<=1)heights[p.level+1]=p.y+p.height
    }
    for(const p of flights){
      if(Math.abs(x-p.x)>=1||Math.abs(z-p.z)>=1)continue
      heights[p.level]=p.y+p.height*(1+(x-p.x)*p.dx+(z-p.z)*p.dz)/2
    }
    const best=heights.reduce((a,b)=>Math.abs(b-reference)<Math.abs(a-reference)?b:a)
    return Math.max(terrain,best)
  }
  function clear(x,z,nx,nz,y,ny){
    const swept={min_x:Math.min(x,nx)-RADIUS,max_x:Math.max(x,nx)+RADIUS,
      min_z:Math.min(z,nz)-RADIUS,max_z:Math.max(z,nz)+RADIUS}
    return !bounds.some(b=>overlaps(b,swept)&&
      !(b.top<=Math.min(y,ny)+1e-6||b.bottom>=Math.max(y,ny)+1.8))
  }
  return {
    ground,terrainGround:world.ground,clearBox:world.clearBox,placementBounds,
    settlementBounds:snapshot.territory_protected_bounds||[PROTECTED],
    territories:snapshot.instances.filter(row=>row.kind==="territorial_claim"),
    step(x,z,nx,nz,previousY){
      const y=ground(x,z,previousY),ny=ground(nx,nz,y)
      if(!clear(x,z,nx,nz,y,ny))return null
      if(!support(x,z)&&!support(nx,nz))return world.step(x,z,nx,nz)
      return Number.isFinite(y)&&Number.isFinite(ny)&&Math.abs(ny-y)<=.300001&&
        world.clearBox(Math.min(x,nx)-RADIUS,Math.max(x,nx)+RADIUS,Math.min(z,nz)-RADIUS,Math.max(z,nz)+RADIUS,
          Math.min(y,ny)+.22,Math.max(y,ny)+1.8)?ny:null
    },
  }
}
