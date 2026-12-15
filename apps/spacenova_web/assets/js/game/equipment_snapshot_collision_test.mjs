import test from "node:test"
import assert from "node:assert/strict"
import {validateEquipmentSnapshot,withEquipmentCollision} from "./equipment_snapshot_collision.mjs"
const revision="eqg:"+"a".repeat(64)
const row={id:"terminal",model_sha256:"b".repeat(64),manifest_sha256:"c".repeat(64),
  x:2,y:0,z:8,yaw:0,bounds:{min_x:1.5,max_x:2.5,min_z:7.5,max_z:8.5}}
const snapshot={surface_revision:revision,instances:[row],protected_bounds:[{min_x:-1,max_x:1,min_z:-1,max_z:9}]}
test("restored collision matches server radius; protected corridor remains walkable",()=>{
  const world=withEquipmentCollision({ground:()=>0,step:()=>0,clearBox:()=>true},validateEquipmentSnapshot(snapshot,revision))
  assert.equal(world.step(1.1,8,1.25,8),null)
  assert.equal(world.step(1.1,8,1.0,8),0)
  assert.equal(world.step(0,8,0,7.9),0)
  assert.equal(world.ground(2,8),0)
  assert.equal(world.placementBounds.length,2)
})
test("invalid revision, overlap and mismatched transform fail closed",()=>{
  assert.throws(()=>validateEquipmentSnapshot(snapshot,"wrong"))
  assert.throws(()=>validateEquipmentSnapshot({...snapshot,instances:[row,{...row,id:"other"}]},revision))
  assert.throws(()=>validateEquipmentSnapshot({...snapshot,instances:[{...row,x:4}]},revision))
})
test("empty snapshot is valid",()=>{
  assert.deepEqual(validateEquipmentSnapshot({...snapshot,instances:[]},revision).instances,[])
})
