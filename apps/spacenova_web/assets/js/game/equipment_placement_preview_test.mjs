import test from "node:test"
import assert from "node:assert/strict"
import {equipmentPreviewPose} from "./equipment_placement_preview.mjs"
const manifest={collision:{size_m:[1,1,2]},interaction:{position_m:[0,0,1.2],radius_m:.75}}
const pilot={x:0,z:0}
const flat={ground:()=>0,clearBox:()=>true}
test("preview rotates envelope and interaction like server",()=>{
  const p=equipmentPreviewPose(manifest,{x:2,z:0,yaw:Math.PI/2},pilot,flat)
  assert.ok(p);assert.ok(Math.abs(p.bounds.min_x-1)<1e-8)
  assert.ok(Math.abs(p.anchor.x-3.2)<1e-8)
  assert.equal(p.y,0)
})
test("preview rejects remote, unsupported, obstructed and overlapping positions",()=>{
  const p={x:2,z:0,yaw:0}
  assert.equal(equipmentPreviewPose(manifest,{...p,x:10},pilot,flat),null)
  assert.equal(equipmentPreviewPose(manifest,p,pilot,{...flat,ground:()=>null}),null)
  assert.equal(equipmentPreviewPose(manifest,p,pilot,{...flat,clearBox:()=>false}),null)
  assert.equal(equipmentPreviewPose(manifest,p,pilot,flat,[{min_x:1,max_x:3,min_z:-1,max_z:1}]),null)
})
