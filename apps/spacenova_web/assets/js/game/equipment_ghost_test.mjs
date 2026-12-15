import test from "node:test"
import assert from "node:assert/strict"
import {equipmentProposal,readEquipmentAsset} from "./equipment_ghost.mjs"
test("proposal follows authoritative coordinate convention and separate rotation",()=>{
  assert.deepEqual(equipmentProposal({x:0,z:8,yaw:0}),{x:0,z:5.5,yaw:0})
  const p=equipmentProposal({x:0,z:8,yaw:Math.PI/2},Math.PI/2)
  assert.equal(p.x,2.5);assert.equal(p.z,8);assert.ok(Math.abs(p.yaw-Math.PI)<1e-8)
})
test("native equipment lookup rejects malformed digest before invoking",async()=>{
  let calls=0
  await assert.rejects(readEquipmentAsset({model_sha256:"../private",model_bytes:100},()=>{calls++}),/Invalid equipment revision/)
  assert.equal(calls,0)
})
