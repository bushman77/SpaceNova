import * as THREE from "three"

export const GRID_HALF=5, CELL_SIZE=2
export const tileBounds=(x,z)=>({min_x:x-1,max_x:x+1,min_z:z-1,max_z:z+1})
export const tileKey=(i,j)=>i+":"+j
export const sameBounds=(a,b)=>!!a&&!!b&&["min_x","max_x","min_z","max_z"].every(k=>Math.abs(a[k]-b[k])<1e-6)
export function claimRow(manifest,world){
  const a=manifest.claim_anchor
  return a&&world.territories?.find(t=>t.id===a.id&&t.owned&&t.x===a.x&&t.z===a.z)||null
}
export function claimSurfaces(row){
  return row?.foundation?[{...row.foundation,i:0,j:0},...(row.foundation_tiles||[])]:[]
}
export function gridCell(proposal,row){
  if(!row||proposal.yaw!==0)return null
  const i=Math.round((proposal.x-row.x)/2),j=Math.round((proposal.z-row.z)/2)
  if(!Number.isInteger(i)||!Number.isInteger(j)||Math.abs(i)>2||Math.abs(j)>2||
     Math.abs(proposal.x-(row.x+2*i))>1e-6||Math.abs(proposal.z-(row.z+2*j))>1e-6)return null
  return {i,j,x:row.x+2*i,z:row.z+2*j,yaw:0}
}
export function adjacent(cell,tiles){return tiles.some(t=>Math.abs(t.i-cell.i)+Math.abs(t.j-cell.j)===1)}
export function cellStatus(row,cell){
  if(!row||!cell)return "Aim inside your claim grid"
  const tiles=claimSurfaces(row)
  if(row.pieces?.some(p=>p.socket==="access"&&p.i===cell.i&&p.j===cell.j))return "Remove ramp or stairs first"
  if(tiles.some(t=>t.i===cell.i&&t.j===cell.j))return "Foundation already built"
  if(!tiles.length)return cell.i===0&&cell.j===0?"":"Build the centre foundation first"
  return adjacent(cell,tiles)?"":"Select a cell touching an existing foundation"
}
export function snapGrid(manifest,proposal,world){
  const row=claimRow(manifest,world)
  if(!row)return proposal
  const dx=proposal.x-row.x,dz=proposal.z-row.z
  if(manifest.blueprint?.id==="granite_foundation"){
    // The first slab has exactly one destination; no precise aiming needed.
    if(!row.foundation)return {x:row.x,z:row.z,yaw:0}
    if(Math.abs(dx)>5.001||Math.abs(dz)>5.001)return {...proposal,yaw:0}
    const i=Math.max(-2,Math.min(2,Math.round(dx/2)))
    const j=Math.max(-2,Math.min(2,Math.round(dz/2)))
    return {x:row.x+2*i,z:row.z+2*j,yaw:0}
  }
  if(manifest.blueprint?.socket&&Math.abs(dx)<=5.001&&Math.abs(dz)<=5.001){
    const q=Math.round(proposal.yaw/(Math.PI/2))
    const center=v=>Math.max(-4,Math.min(4,2*Math.round(v/2)))
    return {x:row.x+center(dx),z:row.z+center(dz),yaw:Math.atan2(Math.sin(q*Math.PI/2),Math.cos(q*Math.PI/2))}
  }
  if(!["wall","doorway"].includes(manifest.blueprint?.shape)||Math.abs(dx)>5.001||Math.abs(dz)>5.001)return proposal
  const q=Math.round(proposal.yaw/(Math.PI/2)),yaw=Math.atan2(Math.sin(q*Math.PI/2),Math.cos(q*Math.PI/2))
  const center=v=>Math.max(-4,Math.min(4,2*Math.round(v/2)))
  const inset=manifest.collision.size_m[2]/2+.001
  const edge=v=>Math.max(-5+inset,Math.min(5-inset,2*Math.round((v-1)/2)+1))
  return q%2===0?{x:row.x+center(dx),z:row.z+edge(dz),yaw}:{x:row.x+edge(dx),z:row.z+center(dz),yaw}
}
// Centre-screen placement ray. Looking down selects closer ground; the
// horizontal fallback retains the existing 2.5 m reach when looking ahead.
export function gridAim(pose,world,fallback,roofY){
  // Intersect the ceiling plane when looking up. Looking down still
  // targets the foundation, which is useful from outside the shelter.
  if(Number.isFinite(roofY)&&pose.pitch>.05){
    const distance=(roofY-pose.y-1.7)/Math.tan(pose.pitch)
    if(distance>=0&&distance<=4)return {...fallback,
      x:pose.x+distance*Math.sin(pose.yaw),z:pose.z-distance*Math.cos(pose.yaw)}
  }
  if(!Number.isFinite(pose.pitch)||pose.pitch>=-.05)return fallback
  const dy=Math.tan(pose.pitch),sin=Math.sin(pose.yaw),cos=Math.cos(pose.yaw)
  for(let d=.1;d<=4.00001;d+=.1){
    const x=pose.x+d*sin,z=pose.z-d*cos,y=world.ground(x,z)
    if(Number.isFinite(y)&&pose.y+1.7+d*dy<=y)return {...fallback,x,z}
  }
  return fallback
}

// Only drawn in construction mode: a world-aligned terrain-following grid.
// Built slabs share one level, so lines follow their tops when crossing them.
export function createConstructionGrid(){
  const geometry=new THREE.BufferGeometry(),positions=new Float32Array(6*20*2*2*3)
  geometry.setAttribute("position",new THREE.BufferAttribute(positions,3))
  const root=new THREE.LineSegments(geometry,new THREE.LineBasicMaterial({
    color:0x78dce1,transparent:true,opacity:.76,depthWrite:false
  }))
  root.frustumCulled=false;root.renderOrder=4;root.visible=false
  return {root,world:null,key:null}
}
export function updateConstructionGrid(grid,row,world){
  grid.root.visible=!!row
  if(!row)return
  const key=row.id+":"+row.x+":"+row.z
  if(grid.key===key&&grid.world===world)return
  grid.world=world;grid.key=key
  const attr=grid.root.geometry.attributes.position
  let n=0
  function point(x,z){
    const y=world.ground(x,z)
    return Number.isFinite(y)?[x,y+.065,z]:null
  }
  for(let i=0;i<=5;i++)for(let j=0;j<20;j++){
    const a=-5+2*i,b=-5+j*.5,c=b+.5
    for(const [u,v] of [[[row.x+a,row.z+b],[row.x+a,row.z+c]],[[row.x+b,row.z+a],[row.x+c,row.z+a]]]){
      const p=point(...u),q=point(...v)
      if(p&&q){attr.setXYZ(n++,...p);attr.setXYZ(n++,...q)}
    }
  }
  grid.root.geometry.setDrawRange(0,n);attr.needsUpdate=true
}
