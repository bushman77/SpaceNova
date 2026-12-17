// Advisory client preview of the server's provisional placement geometry.
// No inventory or authority is established by these local checks.
import {claimBounds,claimBlocker,withinOwnedClaim,TERRITORY_HALF,CONSOLE_RELIEF} from "./territorial_claim.mjs"

import {claimRow,claimSurfaces,gridCell,cellStatus,snapGrid,sameBounds} from "./construction_grid.mjs"

export function snapClaimFoundation(manifest,proposal,world){
  return snapGrid(manifest,proposal,world)
}
export function claimFoundationTarget(manifest,proposal,world){
  if(manifest.blueprint?.id!=="granite_foundation")return null
  const row=claimRow(manifest,world),cell=gridCell(proposal,row)
  return row&&cell&&!cellStatus(row,cell)?{...row,cell}:null
}
export function equipmentPreviewPose(manifest, proposal, pilot, world, existing=[], onBlocked){
  const reject=message=>{onBlocked?.(message);return null}
  const {x,z,yaw}=proposal
  const foundation=claimFoundationTarget(manifest,proposal,world)
  if(manifest.blueprint?.id==="granite_foundation"&&!foundation)return null
  const terrainGround=world.terrainGround||world.ground
  const [w,h,d]=manifest.collision.size_m
  if(![x,z,yaw,pilot.x,pilot.z,w,h,d].every(Number.isFinite)||Math.abs(yaw)>Math.PI||
     [w,h,d].some(v=>v<.05||v>30))return null
  if(Math.hypot(x-pilot.x,z-pilot.z)>4)return reject("Move within 4 m of the target")
  const c=Math.cos(yaw),s=Math.sin(yaw),hx=(w*Math.abs(c)+d*Math.abs(s))/2,hz=(w*Math.abs(s)+d*Math.abs(c))/2
  const b={min_x:x-hx,max_x:x+hx,min_z:z-hz,max_z:z+hz}
  const half=manifest.half===TERRITORY_HALF||manifest.half===256?manifest.half:60
  if(manifest.kind==="territorial_claim"){
    const reason=claimBlocker(claimBounds(x,z),world)
    if(reason)return reject(reason)
  }
  if(b.min_x< -half||b.max_x>half||b.min_z< -half||b.max_z>half)return null
  if(manifest.blueprint&&half>60&&!withinOwnedClaim(b,world))return null
  if(pilot.x>=b.min_x-.3&&pilot.x<=b.max_x+.3&&pilot.z>=b.min_z-.3&&pilot.z<=b.max_z+.3)return reject("Step outside the selected area")
  if(existing.some(a=>{
    // Only the snapped own, unbuilt claim's exact pedestal envelope is ignored.
    if(foundation){
      if(foundation.cell.i===0&&foundation.cell.j===0&&sameBounds(a,foundation.bounds))return false
      if(claimSurfaces(foundation).some(t=>sameBounds(a,t.bounds)))return false
    }
    return b.min_x<=a.max_x&&b.max_x>=a.min_x&&b.min_z<=a.max_z&&b.max_z>=a.min_z
  }))return reject("Equipment in the way · move to clear ground")
  const nx=Math.max(1,Math.ceil((b.max_x-b.min_x)/.25)),nz=Math.max(1,Math.ceil((b.max_z-b.min_z)/.25))
  const clearing=!!foundation||manifest.kind==="territorial_claim"
  const relief=foundation ? 2 : clearing ? CONSOLE_RELIEF : .10
  let low=Infinity,y=-Infinity
  for(let i=0;i<=nx;i++)for(let j=0;j<=nz;j++){
    const height=terrainGround(b.min_x+(b.max_x-b.min_x)*i/nx,b.min_z+(b.max_z-b.min_z)*j/nz)
    if(!Number.isFinite(height))return reject("Missing ground under the target")
    low=Math.min(low,height);y=Math.max(y,height)
    if(y-low>relief+1e-8)return reject("Slope too steep · move to a gentler section")
  }
  if((half===60&&(y<-.2||y+h>2))||!world.clearBox(b.min_x,b.max_x,b.min_z,b.max_z,Math.min(y+h,y+.22),y+h,clearing))return reject("Obstacle in the way · move to clear ground")
  const [ax,ay,az]=manifest.interaction.position_m
  const anchor={x:x+c*ax+s*az,y:y+ay,z:z-s*ax+c*az,radius_m:manifest.interaction.radius_m}
  const ground=terrainGround(anchor.x,anchor.z)
  if(!Number.isFinite(ground)||Math.abs(ground-y)>relief+1e-8)
    return reject("Approach too steep · rotate or move uphill")
  if(foundation){
    const lift=proposal.lift??0
    if(!Number.isInteger(lift)||lift< -1||lift>18||(foundation.foundation&&lift!==0))return null
    const top=foundation.foundation?.top_y??(y+.15+lift*.1)
    const blocks=Math.max(1,Math.ceil((top-low-1e-6)/2))
    if(y>top-.02+1e-6)return reject("Ground above floor · extend downhill")
    if(blocks>(foundation.foundation?3:1)||(!foundation.foundation&&top>foundation.y+2.000001))
      return reject(foundation.foundation?"Drop exceeds three blocks":"Lower the foundation with Ctrl + scroll")
    if((!foundation.foundation&&top<foundation.y+.015)||
       !world.clearBox(b.min_x,b.max_x,b.min_z,b.max_z,top+.22,top+1.8,true))return null
    return {x,y:top-2*blocks,z,yaw,bounds:b,anchor,foundation:{top_y:top,blocks}}
  }
  return {x,y,z,yaw,bounds:b,anchor}
}
