import test from "node:test"
import assert from "node:assert/strict"
import {resourceColliders,clearResourceStep} from "./resource_collision.mjs"

const deposit={id:"granite",generation:0,shape:"deposit",method:"cut",x:0,z:0,collision_radius:.95}
const colliders=resourceColliders([deposit])
test("large deposits are solid but loose rocks and gathered materials are not",()=>{
  assert.deepEqual(colliders,[{id:"granite",generation:0,x:0,z:0,radius:.95}])
  assert.deepEqual(resourceColliders([{...deposit,shape:"loose_stone",method:"hand"},
    {...deposit,collision_radius:Infinity},{...deposit,collision_radius:-1}]),[])
  assert.equal(clearResourceStep(colliders,-1.4,0,-1.22,0),false)
  assert.equal(clearResourceStep(colliders,0,-2,0,2),false)
  assert.equal(clearResourceStep(colliders,-1.4,0,-1.4,.18),true)
  assert.equal(clearResourceStep(colliders,-2,1.26,2,1.26),true)
  assert.equal(clearResourceStep([],0,-2,0,2),true)
})
test("respawning deposits allow escape, not walking further into a boulder",()=>{
  assert.equal(clearResourceStep(colliders,.6,0,.78,0),true)
  assert.equal(clearResourceStep(colliders,.6,0,.42,0),false)
  assert.equal(clearResourceStep(colliders,.06,0,-.12,0),false)
  assert.equal(clearResourceStep(colliders,0,0,.18,0),true)
  assert.equal(clearResourceStep(colliders,0,0,0,0),true)
})
