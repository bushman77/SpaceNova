import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {createLocalCollision} from "./compiled_local_collision.mjs"
import {claimBounds,claimable,withinOwnedClaim,claimConsole,claimHologram,createClaimAreaProjection,updateClaimAreaProjection,colorClaimArea} from "./territorial_claim.mjs"
import {validateEquipmentSnapshot,withEquipmentCollision} from "./equipment_snapshot_collision.mjs"
import {equipmentPreviewPose,snapClaimFoundation,claimFoundationTarget} from "./equipment_placement_preview.mjs"

const world={ground:()=>7,clearBox:()=>true,step:(x,z,nx,nz)=>({x:nx,z:nz})}
test("whole claim avoids settlement, other claims and edge of supported sector",()=>{
  assert.equal(claimable(claimBounds(86,0),world),false)
  assert.equal(claimable(claimBounds(86.01,0),world),true)
  assert.equal(claimable(claimBounds(252,0),world),true)
  assert.equal(claimable(claimBounds(112,0),{...world,territories:[{territory:claimBounds(90,0),owned:false}]}),false)
  assert.equal(claimable(claimBounds(112.01,0),{...world,territories:[{territory:claimBounds(90,0),owned:true}]}),false)
  assert.equal(claimable(claimBounds(90,0),{...world,ground:(x)=>x===79?null:7}),false)
})
test("claimed plot permits only fully contained own structures",()=>{
  const own={...world,territories:[{territory:claimBounds(90,0),owned:true}]}
  assert.equal(withinOwnedClaim({min_x:88,max_x:92,min_z:-1,max_z:1},own),true)
  assert.equal(withinOwnedClaim({min_x:100,max_x:102,min_z:-1,max_z:1},own),false)
  const descriptor={half:8000,blueprint:{id:"wall"},collision:{size_m:[2,1,.4]},interaction:{position_m:[0,0,.5],radius_m:1}}
  assert.ok(equipmentPreviewPose(descriptor,{x:90,z:0,yaw:0},{x:90,z:2.5},own))
  assert.equal(equipmentPreviewPose(descriptor,{x:90,z:0,yaw:0},{x:90,z:2.5},world),null)
})
test("the pedestal is solid but the territory is walkable",()=>{
  const row={id:"claim",kind:"territorial_claim",owned:true,x:90,y:7,z:0,yaw:0,height_m:1.2,
    bounds:{min_x:89.6,max_x:90.4,min_z:-.4,max_z:.4},territory:claimBounds(90,0)}
  const snap=validateEquipmentSnapshot({surface_revision:"r",instances:[row],protected_bounds:[]},"r")
  const combined=withEquipmentCollision(world,snap)
  assert.equal(combined.step(89,0,90,0),null)
  assert.ok(combined.step(92,0,93,0))
  const box=new THREE.Box3().setFromObject(claimConsole())
  assert.ok(box.min.x>=-.4&&box.max.x<=.4&&box.max.y<=1.2)
  const hologram=new THREE.Box3().setFromObject(claimHologram())
  assert.equal(hologram.max.x-hologram.min.x,22)
  assert.throws(()=>validateEquipmentSnapshot({...snap,instances:[{...row,territory:claimBounds(91,0)}]},"r"))
})

test("claim projection spans the complete world-aligned plot and follows terrain",()=>{
  const area=createClaimAreaProjection()
  let reads=0
  const slope={ground:(x,z)=>{reads++;return 7+(x-90)*.2+z*.1}}
  assert.equal(updateClaimAreaProjection(area,slope,90,7,0),true)
  const box=new THREE.Box3().setFromObject(area.root)
  assert.equal(box.min.x,-11);assert.equal(box.max.x,11)
  assert.equal(box.min.z,-11);assert.equal(box.max.z,11)
  const pos=area.surface.attributes.position
  assert.ok(Math.abs(pos.getY(0)-(-3.3+.08))<1e-6)
  assert.ok(Math.abs(pos.getY(pos.count-1)-(3.3+.08))<1e-6)
  const before=reads
  assert.equal(updateClaimAreaProjection(area,slope,90,7,0),true)
  assert.equal(reads,before,"stationary previews reuse the sampled geometry")
  colorClaimArea(area,true)
  assert.ok(area.materials.every(m=>m.color.getHex()===0x41de99&&m.depthWrite===false))
  assert.equal(updateClaimAreaProjection(area,{ground:()=>null},90,7,0),false)
  colorClaimArea(area,false)
  assert.ok(area.materials.every(m=>m.color.getHex()===0xef5350))
  assert.ok([...area.surface.attributes.position.array].every(Number.isFinite))
})

test("first foundation snaps to the owned unbuilt pedestal only, without bypassing terrain or occupancy",()=>{
  const row={id:"claim",kind:"territorial_claim",owned:true,x:90,y:7,z:0,yaw:.5,height_m:1.2,
    bounds:{min_x:89.5,max_x:90.5,min_z:-.5,max_z:.5},territory:claimBounds(90,0),foundation:null}
  const descriptor={half:8000,blueprint:{id:"granite_foundation"},claim_anchor:{id:"claim",x:90,z:0,yaw:0},
    collision:{size_m:[2,2,2]},interaction:{position_m:[0,0,0],radius_m:1}}
  const local={...world,territories:[row],placementBounds:[row.bounds]}
  const proposal=snapClaimFoundation(descriptor,{x:90.4,z:.3,yaw:.9},local)
  assert.deepEqual(proposal,{x:90,z:0,yaw:0})
  assert.deepEqual(claimFoundationTarget(descriptor,proposal,local).cell,{i:0,j:0,x:90,z:0,yaw:0})
  const pose=equipmentPreviewPose(descriptor,proposal,{x:90,z:2.5},local,local.placementBounds)
  assert.ok(pose)
  assert.ok(Math.abs(pose.y-5.15)<1e-8)
  assert.ok(Math.abs(pose.foundation.top_y-7.15)<1e-8)
  assert.equal(equipmentPreviewPose(descriptor,proposal,{x:90,z:1.1},local,local.placementBounds),null)
  assert.equal(equipmentPreviewPose(descriptor,proposal,{x:90,z:5},local,local.placementBounds),null)
  assert.equal(equipmentPreviewPose(descriptor,proposal,{x:90,z:2.5},{...local,ground:(x)=>x<90?4:7},local.placementBounds),null)
  assert.equal(equipmentPreviewPose(descriptor,proposal,{x:90,z:2.5},local,[...local.placementBounds,{min_x:89,max_x:89.2,min_z:-1,max_z:1}]),null)
  for(const changed of [{...row,owned:false},{...row,foundation:{top_y:7.15}}]){
    const modified={...local,territories:[changed]}
    assert.equal(claimFoundationTarget(descriptor,proposal,modified),null)
    assert.equal(equipmentPreviewPose(descriptor,proposal,{x:90,z:2.5},modified,local.placementBounds),null)
  }
  assert.equal(claimFoundationTarget({...descriptor,blueprint:{id:"granite_wall"}},proposal,local),null)
})
test("installed slab supports walking and preserves the pedestal obstacle",()=>{
  const row={id:"claim",kind:"territorial_claim",owned:true,x:90,y:7,z:0,yaw:0,height_m:1.2,
    bounds:{min_x:89.6,max_x:90.4,min_z:-.4,max_z:.4},territory:claimBounds(90,0),
    foundation:{bounds:{min_x:89,max_x:91,min_z:-1,max_z:1},top_y:7.15,thickness_m:2}}
  const snapshot=validateEquipmentSnapshot({surface_revision:"r",instances:[row],protected_bounds:[]},"r")
  const real={...world,step:()=>7}
  const combined=withEquipmentCollision(real,snapshot)
  assert.equal(combined.terrainGround(90,0),7)
  assert.equal(combined.ground(90,0),7.15)
  assert.equal(combined.step(90,1.1,90,.95),7.15)
  assert.equal(combined.step(90,.95,90,1.1),7)
  assert.equal(combined.step(90,.72,90,.6),null)
  assert.ok(combined.placementBounds.some(b=>b.min_x===89&&b.max_x===91))
  assert.throws(()=>validateEquipmentSnapshot({...snapshot,instances:[{...row,foundation:{...row.foundation,top_y:20}}]},"r"))
})

const kit={kind:"territorial_claim",entry_id:"kit",surface_revision:"r",half:8000,
  collision:{size_m:[.8,1.2,.8]},interaction:{position_m:[0,0,.75],radius_m:1.5}}
test("a distant hillside accepts a level console, centre cube and downhill extension",()=>{
  // A 70% grade spanning two regional cells on each axis.
  const hill=createLocalCollision({
    positions:new Float32Array([620,39,-20,660,39,-20,620,11,20,660,11,20]),
    indices:new Uint32Array([0,1,2,1,3,2]),triangleFlags:new Uint32Array([65536,65536])
  })
  const target={x:640,z:0,yaw:0},pilot={x:640,z:2.5}
  const pose=equipmentPreviewPose(kit,target,pilot,hill)
  assert.ok(Math.abs(pose.y-25.28)<1e-6)
  const row={...target,y:pose.y,id:"c",owned:true,kind:kit.kind,bounds:pose.bounds,
    territory:claimBounds(640,0),height_m:1.2}
  const descriptor={half:8000,blueprint:{id:"granite_foundation"},claim_anchor:row,
    collision:{size_m:[2,2,2]},interaction:{position_m:[0,0,0],radius_m:1}}
  const local=()=>withEquipmentCollision(hill,validateEquipmentSnapshot({
    surface_revision:"r",protected_bounds:[],instances:[row]},"r"))
  const centre=equipmentPreviewPose(descriptor,target,pilot,local(),[row.bounds])
  assert.ok(Math.abs(centre.foundation.top_y-25.85)<1e-6)
  row.foundation={top_y:centre.foundation.top_y,thickness_m:2,bounds:{min_x:639,max_x:641,min_z:-1,max_z:1}}
  const down=equipmentPreviewPose(descriptor,{...target,z:2},{...pilot,z:4.5},local(),local().placementBounds)
  assert.equal(down.foundation.blocks,2)
  assert.equal(down.foundation.top_y,centre.foundation.top_y)
  assert.equal(equipmentPreviewPose(kit,target,pilot,{...hill,ground:(_,z)=>z<0?20:25}),null)
})
test("server settlement reserves block whole plots and the outer edge stays bounded",()=>{
  const reserved={min_x:400,max_x:500,min_z:0,max_z:100}
  const snapshot={instances:[],protected_bounds:[],surface_revision:"r",territory_protected_bounds:[reserved]}
  const local=withEquipmentCollision(world,validateEquipmentSnapshot(snapshot,"r"))
  assert.equal(claimable(claimBounds(511,50),local),false)
  assert.equal(claimable(claimBounds(511.05,50),local),true)
  assert.equal(claimable(claimBounds(-7989,7989),local),true)
  assert.equal(claimable(claimBounds(-7989,7989.05),local),false)
  assert.throws(()=>validateEquipmentSnapshot({...snapshot,territory_protected_bounds:[{}]},"r"))
})
test("projector directs the pilot out of town and invalidates a survey over missing ground",async()=>{
  const {EquipmentGhost}=await import("./equipment_ghost.mjs")
  const ghost=Object.create(EquipmentGhost.prototype)
  const channel={push(){return {receive(key,cb){if(key==="ok")cb({...kit,can_confirm:true});return this}}}}
  const ctx={id:"r",channel,pose:{x:79,z:2.5,yaw:0,y:7},world,interior:{node:new THREE.Group()}}
  Object.assign(ghost,{context:()=>ctx,generation:0,panel:{},title:{},status:{},survey:{},confirm:{},rotate:{}})
  await ghost.start({id:"kit"},{projector:true})
  assert.match(ghost.title.textContent,/22 × 22 m/)
  assert.match(ghost.status.textContent,/Protected settlement · move 8 m east/)
  assert.equal(ghost.survey.disabled,true)
  ctx.pose.x=640
  ghost.frame()
  assert.equal(ghost.survey.disabled,false)
  await ghost.toolAction()
  assert.equal(ghost.active.approved,true)
  ctx.world={...world,ground:(x,z)=>x===643&&z===1?null:7}
  ghost.frame()
  assert.match(ghost.status.textContent,/no supported ground/)
  assert.equal(ghost.confirm.disabled,true)
  assert.equal(ghost.active.approved,false)
  ctx.world={...world,territories:[{territory:claimBounds(662,0)}]}
  ghost.frame()
  assert.match(ghost.status.textContent,/Another claim · move 1 m west/)
  ghost.cancel()
})
