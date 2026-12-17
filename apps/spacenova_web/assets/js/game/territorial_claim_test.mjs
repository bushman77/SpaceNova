import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {claimBounds,claimable,withinOwnedClaim,claimConsole,claimHologram,createClaimAreaProjection,updateClaimAreaProjection,colorClaimArea} from "./territorial_claim.mjs"
import {validateEquipmentSnapshot,withEquipmentCollision} from "./equipment_snapshot_collision.mjs"
import {equipmentPreviewPose} from "./equipment_placement_preview.mjs"

const world={ground:()=>7,clearBox:()=>true,step:(x,z,nx,nz)=>({x:nx,z:nz})}
test("whole claim avoids settlement, other claims and edge of supported sector",()=>{
  assert.equal(claimable(claimBounds(80,0),world),false)
  assert.equal(claimable(claimBounds(80.01,0),world),true)
  assert.equal(claimable(claimBounds(252,0),world),false)
  assert.equal(claimable(claimBounds(99,0),{...world,territories:[{territory:claimBounds(90,0),owned:false}]}),false)
  assert.equal(claimable(claimBounds(100.01,0),{...world,territories:[{territory:claimBounds(90,0),owned:true}]}),false)
  assert.equal(claimable(claimBounds(90,0),{...world,ground:(x)=>x===85?null:7}),false)
})
test("claimed plot permits only fully contained own structures",()=>{
  const own={...world,territories:[{territory:claimBounds(90,0),owned:true}]}
  assert.equal(withinOwnedClaim({min_x:88,max_x:92,min_z:-1,max_z:1},own),true)
  assert.equal(withinOwnedClaim({min_x:94,max_x:96,min_z:-1,max_z:1},own),false)
  const descriptor={half:256,blueprint:{id:"wall"},collision:{size_m:[2,1,.4]},interaction:{position_m:[0,0,.5],radius_m:1}}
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
  assert.equal(hologram.max.x-hologram.min.x,10)
  assert.throws(()=>validateEquipmentSnapshot({...snap,instances:[{...row,territory:claimBounds(91,0)}]},"r"))
})

test("claim projection spans the complete world-aligned plot and follows terrain",()=>{
  const area=createClaimAreaProjection()
  let reads=0
  const slope={ground:(x,z)=>{reads++;return 7+(x-90)*.2+z*.1}}
  assert.equal(updateClaimAreaProjection(area,slope,90,7,0),true)
  const box=new THREE.Box3().setFromObject(area.root)
  assert.equal(box.min.x,-5);assert.equal(box.max.x,5)
  assert.equal(box.min.z,-5);assert.equal(box.max.z,5)
  const pos=area.surface.attributes.position
  assert.ok(Math.abs(pos.getY(0)-(-1.5+.08))<1e-6)
  assert.ok(Math.abs(pos.getY(pos.count-1)-(1.5+.08))<1e-6)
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
