// Advisory client preview of the server's provisional placement geometry.
// No inventory or authority is established by these local checks.
import {claimBounds,claimable,withinOwnedClaim} from "./territorial_claim.mjs"

function availableAnchor(manifest,world){
  const a=manifest.claim_anchor
  if(manifest.blueprint?.id!=="granite_foundation"||!a)return null
  return world.territories?.find(t=>t.id===a.id&&t.owned&&!t.foundation&&t.x===a.x&&t.z===a.z)||null
}
export function snapClaimFoundation(manifest,proposal,world){
  const a=availableAnchor(manifest,world)
  return a&&Math.hypot(proposal.x-a.x,proposal.z-a.z)<=1.25?{x:a.x,z:a.z,yaw:0}:proposal
}
export function claimFoundationTarget(manifest,proposal,world){
  const a=availableAnchor(manifest,world)
  return a&&proposal.x===a.x&&proposal.z===a.z&&proposal.yaw===0?a:null
}
export function equipmentPreviewPose(manifest, proposal, pilot, world, existing=[]){
  const {x,z,yaw}=proposal
  const foundation=claimFoundationTarget(manifest,proposal,world)
  const terrainGround=world.terrainGround||world.ground
  const [w,h,d]=manifest.collision.size_m
  if(![x,z,yaw,pilot.x,pilot.z,w,h,d].every(Number.isFinite)||Math.abs(yaw)>Math.PI||
     [w,h,d].some(v=>v<.05||v>30)||Math.hypot(x-pilot.x,z-pilot.z)>4)return null
  const c=Math.cos(yaw),s=Math.sin(yaw),hx=(w*Math.abs(c)+d*Math.abs(s))/2,hz=(w*Math.abs(s)+d*Math.abs(c))/2
  const b={min_x:x-hx,max_x:x+hx,min_z:z-hz,max_z:z+hz}
  const half=manifest.half===256?256:60
  if(b.min_x< -half||b.max_x>half||b.min_z< -half||b.max_z>half)return null
  if(manifest.kind==="territorial_claim"&&!claimable(claimBounds(x,z),world))return null
  if(manifest.blueprint&&half===256&&!withinOwnedClaim(b,world))return null
  if(pilot.x>=b.min_x-.3&&pilot.x<=b.max_x+.3&&pilot.z>=b.min_z-.3&&pilot.z<=b.max_z+.3)return null
  if(existing.some(a=>{
    // Only the snapped own, unbuilt claim's exact pedestal envelope is ignored.
    if(foundation&&["min_x","max_x","min_z","max_z"].every(k=>a[k]===foundation.bounds[k]))return false
    return b.min_x<=a.max_x&&b.max_x>=a.min_x&&b.min_z<=a.max_z&&b.max_z>=a.min_z
  }))return null
  const nx=Math.max(1,Math.ceil((b.max_x-b.min_x)/.25)),nz=Math.max(1,Math.ceil((b.max_z-b.min_z)/.25))
  let low=Infinity,y=-Infinity
  for(let i=0;i<=nx;i++)for(let j=0;j<=nz;j++){
    const height=terrainGround(b.min_x+(b.max_x-b.min_x)*i/nx,b.min_z+(b.max_z-b.min_z)*j/nz)
    if(!Number.isFinite(height))return null
    low=Math.min(low,height);y=Math.max(y,height)
    if(y-low>.10)return null
  }
  if((half===60&&(y<-.2||y+h>2))||!world.clearBox(b.min_x,b.max_x,b.min_z,b.max_z,Math.min(y+h,y+.22),y+h))return null
  const [ax,ay,az]=manifest.interaction.position_m
  const anchor={x:x+c*ax+s*az,y:y+ay,z:z-s*ax+c*az,radius_m:manifest.interaction.radius_m}
  const ground=terrainGround(anchor.x,anchor.z)
  if(!Number.isFinite(ground)||Math.abs(ground-y)>.10)return null
  if(foundation){
    const top=y+.15
    if(top<foundation.y+.04||top>foundation.y+.26||
       !world.clearBox(b.min_x,b.max_x,b.min_z,b.max_z,top+.22,top+1.8))return null
    return {x,y:top-.25,z,yaw,bounds:b,anchor,foundation:{top_y:top}}
  }
  return {x,y,z,yaw,bounds:b,anchor}
}
