import test from "node:test"
import assert from "node:assert/strict"
import {snapGrid,gridCell,gridAim,cellStatus,createConstructionGrid,updateConstructionGrid,tileBounds} from "./construction_grid.mjs"
import {equipmentPreviewPose} from "./equipment_placement_preview.mjs"
import {withEquipmentCollision,validateEquipmentSnapshot} from "./equipment_snapshot_collision.mjs"
import {claimBounds} from "./territorial_claim.mjs"
const foundation={bounds:tileBounds(90,0),top_y:7.15,thickness_m:2}
const bare={id:"claim",kind:"territorial_claim",owned:true,x:90,y:7,z:0,yaw:0,height_m:1.2,
  bounds:{min_x:89.6,max_x:90.4,min_z:-.4,max_z:.4},territory:claimBounds(90,0),foundation:null,foundation_tiles:[]}
const row={...bare,foundation}
const descriptor={half:256,blueprint:{id:"granite_foundation",shape:"foundation"},claim_anchor:{id:"claim",x:90,z:0,yaw:0},
  collision:{size_m:[2,2,2]},interaction:{position_m:[0,0,0],radius_m:1}}
const terrain={ground:()=>7,clearBox:()=>true,step:()=>7}
const snapshot=r=>({surface_revision:"r",protected_bounds:[],instances:[r]})
const world=r=>withEquipmentCollision(terrain,validateEquipmentSnapshot(snapshot(r),"r"))
test("first tile is pinned to the claim and subsequent aim locks to stable two metre cells",()=>{
  assert.deepEqual(snapGrid(descriptor,{x:87,z:3.4,yaw:2},world(bare)),{x:90,z:0,yaw:0})
  const w=world(row)
  assert.deepEqual(snapGrid(descriptor,{x:91.7,z:.7,yaw:.7},w),{x:92,z:0,yaw:0})
  assert.deepEqual(snapGrid(descriptor,{x:92.4,z:-.5,yaw:-1},w),{x:92,z:0,yaw:0})
  assert.equal(cellStatus(row,gridCell({x:90,z:0,yaw:0},row)),"Foundation already built")
  assert.match(cellStatus(row,gridCell({x:94,z:0,yaw:0},row)),/touching/)
  assert.equal(cellStatus(row,gridCell({x:92,z:0,yaw:0},row)),"")
  assert.equal(gridCell({x:96,z:0,yaw:0},row),null)
  const fallback={x:90,z:2.5,yaw:0}
  const close=gridAim({x:90,y:7,z:4,yaw:0,pitch:-Math.PI/4},w,fallback)
  assert.ok(close.z>2&&close.z<2.5)
  assert.deepEqual(gridAim({x:90,y:7,z:4,yaw:0,pitch:0},w,fallback),fallback)
})
test("adjacent grid tiles share a level, but do not waive obstruction or unsupported ground",()=>{
  const w=world(row),target={x:92,z:0,yaw:0},pilot={x:92,z:2.5}
  const pose=equipmentPreviewPose(descriptor,target,pilot,w,w.placementBounds)
  assert.ok(pose);assert.equal(pose.foundation.top_y,7.15)
  assert.equal(equipmentPreviewPose(descriptor,{x:94,z:0,yaw:0},pilot,w,w.placementBounds),null)
  assert.equal(equipmentPreviewPose(descriptor,target,pilot,w,[...w.placementBounds,tileBounds(92,0)]),null)
  assert.equal(equipmentPreviewPose(descriptor,target,pilot,{...w,terrainGround:()=>1},w.placementBounds),null)
  assert.equal(equipmentPreviewPose(descriptor,target,pilot,{...w,terrainGround:()=>7.3},w.placementBounds),null)
  const rough={...world(bare),terrainGround:(x)=>7+(x-90)*.08}
  const first=equipmentPreviewPose(descriptor,{x:90,z:0,yaw:0},{x:90,z:2.5},rough,rough.placementBounds)
  assert.ok(first,"partially embed the slab on modestly uneven ground")
  assert.ok(Math.abs(first.foundation.top_y-7.23)<1e-6)
})
test("rendered grid lines cover the whole claim and are cached on a stationary snapshot",()=>{
  const grid=createConstructionGrid(),w=world(row)
  updateConstructionGrid(grid,row,w)
  const vertices=grid.root.geometry.attributes.position
  const count=grid.root.geometry.drawRange.count
  assert.equal(count,480)
  const xs=[],zs=[]
  for(let i=0;i<count;i++){xs.push(vertices.getX(i));zs.push(vertices.getZ(i))}
  assert.deepEqual([Math.min(...xs),Math.max(...xs),Math.min(...zs),Math.max(...zs)],[85,95,-5,5])
  const version=vertices.version
  updateConstructionGrid(grid,row,w);assert.equal(vertices.version,version)
  updateConstructionGrid(grid,null,w);assert.equal(grid.root.visible,false)
})
test("connected snapshot exposes a continuous walking surface and rejects disconnected or malformed tiles",()=>{
  const tile={i:1,j:0,bounds:tileBounds(92,0),top_y:7.15,thickness_m:2}
  const extended={...row,foundation_tiles:[tile]}
  const w=world(extended)
  assert.equal(w.ground(92,0),7.15)
  assert.equal(w.step(90.9,.8,91.05,.8),7.15)
  assert.equal(w.step(92.9,.8,93.05,.8),7)
  assert.equal(w.step(90,.8,90,.6),null)
  assert.throws(()=>validateEquipmentSnapshot(snapshot({...row,foundation_tiles:[{...tile,i:2,bounds:tileBounds(94,0)}]}),"r"))
  assert.throws(()=>validateEquipmentSnapshot(snapshot({...row,foundation_tiles:[tile,tile]}),"r"))
  assert.throws(()=>validateEquipmentSnapshot(snapshot({...row,foundation_tiles:[{...tile,top_y:8}]}),"r"))
})
test("wall previews snap to cardinal edges rather than free rotation",()=>{
  const wall={...descriptor,blueprint:{id:"granite_wall",shape:"wall"},collision:{size_m:[2,1.8,.28]}}
  const w=world(row)
  const a=snapGrid(wall,{x:91.8,z:2.7,yaw:.15},w)
  assert.deepEqual(a,{x:92,z:3,yaw:0})
  const b=snapGrid(wall,{x:91.2,z:2.1,yaw:1.5},w)
  assert.equal(b.x,91);assert.equal(b.z,2);assert.ok(Math.abs(b.yaw-Math.PI/2)<1e-9)
})

test("height adjustment is locked after the centre and downhill columns end at three cubes",()=>{
  const first=world(bare),w=world(row),pilot={x:90,z:2.5}
  const lift=n=>equipmentPreviewPose(descriptor,{x:90,z:0,yaw:0,lift:n},pilot,first,first.placementBounds)
  assert.equal(lift(8).foundation.top_y,7.95)
  assert.equal(lift(19),null)
  const down=(y,lift=0)=>equipmentPreviewPose(descriptor,{x:92,z:0,yaw:0,lift},pilot,{...w,terrainGround:()=>y},w.placementBounds)
  assert.equal(down(5).foundation.blocks,2)
  assert.equal(down(2).foundation.blocks,3)
  assert.equal(down(1),null)
  assert.equal(down(7,1),null)
  const tile={i:1,j:0,bounds:tileBounds(92,0),top_y:7.15,thickness_m:6}
  assert.equal(world({...row,foundation_tiles:[tile]}).ground(92,0),7.15)
})
