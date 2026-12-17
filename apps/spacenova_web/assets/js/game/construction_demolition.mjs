import {claimSurfaces} from "./construction_grid.mjs"

const REACH=4

// Pick the actual foremost piece under the centre-screen ray, including
// foreign claims so they cannot be selected through. Never pick free ground.
export function demolitionTarget(pose,world){
  if(!pose||![pose.x,pose.y,pose.z,pose.yaw,pose.pitch].every(Number.isFinite))return null
  const origin=[pose.x,pose.y+1.7,pose.z]
  const c=Math.cos(pose.pitch)
  const direction=[c*Math.sin(pose.yaw),Math.sin(pose.pitch),-c*Math.cos(pose.yaw)]
  function intersection(min,max){
    let near=0,far=Infinity
    for(let axis=0;axis<3;axis++){
      if(Math.abs(direction[axis])<1e-9){
        if(origin[axis]<min[axis]||origin[axis]>max[axis])return null
        continue
      }
      const a=(min[axis]-origin[axis])/direction[axis],b=(max[axis]-origin[axis])/direction[axis]
      near=Math.max(near,Math.min(a,b));far=Math.min(far,Math.max(a,b))
      if(near>far)return null
    }
    return near
  }
  let closest=null
  function candidate(row,kind,i,j,bounds,bottom,top,name,level=0){
    const min=[bounds.min_x,bottom,bounds.min_z],max=[bounds.max_x,top,bounds.max_z]
    const distance=intersection(min,max)
    if(distance===null||closest&&distance>=closest.distance)return
    const x=(min[0]+max[0])/2,z=(min[2]+max[2])/2
    closest={name,level,claim_id:row.id,kind,i,j,owned:row.owned,min,max,distance,
      inReach:Math.hypot(x-pose.x,z-pose.z)<=REACH,
      key:row.id+":"+kind+":"+i+":"+j+":"+level}
  }
  for(const row of world.territories||[]){
    const base=row.foundation?.top_y??row.y
    candidate(row,"claim",0,0,row.bounds,base,base+row.height_m)
    for(const p of row.pieces||[])candidate(row,p.socket,p.i,p.j,p.bounds,p.y,p.y+p.height,p.blueprint.name,p.level)
    for(const f of claimSurfaces(row))candidate(row,"foundation",f.i,f.j,f.bounds,f.top_y-f.thickness_m,f.top_y)
  }
  if(!closest||!closest.inReach)return null
  // Terrain should hide pieces on the opposite side of a hill.
  const ground=world.terrainGround||world.ground
  if(typeof ground==="function"){
    for(let t=.10;t<closest.distance-.05;t+=.10){
      const x=origin[0]+direction[0]*t,z=origin[2]+direction[2]*t,y=origin[1]+direction[1]*t
      const floor=ground(x,z)
      if(!Number.isFinite(floor)||floor>y+.02)return null
    }
  }
  return closest
}

export function demolitionPayload(target,slot){
  return {claim_id:target.claim_id,kind:target.kind,i:target.i,j:target.j,slot,...(target.level?{level:target.level}:{})}
}
