import test from "node:test"
import assert from "node:assert/strict"
import {demolitionTarget,demolitionPayload} from "./construction_demolition.mjs"
import {EquipmentGhost} from "./equipment_ghost.mjs"

const slab=(x,z,i,j)=>({i,j,bounds:{min_x:x-1,max_x:x+1,min_z:z-1,max_z:z+1},top_y:.2,thickness_m:.25})
const claim={id:"claim",owned:true,x:0,z:0,y:0,yaw:0,height_m:1.2,
  bounds:{min_x:-.4,max_x:.4,min_z:-.4,max_z:.4},
  foundation:slab(0,0,0,0),foundation_tiles:[slab(2,0,1,0)]}
const world={territories:[claim],ground:()=>0}
const pose=(x,z,pitch=-.25)=>({x,z,y:0,yaw:0,pitch})

test("aim picks the console or the projected foundation by its actual ray",()=>{
  const a=demolitionTarget(pose(0,2.5),world)
  assert.equal(a.kind,"claim")
  const b=demolitionTarget(pose(2,2.5,-.55),world)
  assert.equal(b.kind,"foundation")
  assert.deepEqual(demolitionPayload(b,"secondary"),{claim_id:"claim",kind:"foundation",i:1,j:0,slot:"secondary"})
  assert.equal(demolitionTarget(pose(2,8,-.25),world),null)
  assert.equal(demolitionTarget(pose(2,2.5,.25),world),null)
  assert.equal(demolitionTarget(pose(2,2.5,-.55),{...world,terrainGround:()=>2}),null)
  assert.equal(demolitionTarget(pose(0,2.5),{...world,territories:[{...claim,owned:false}]}).owned,false)
})

test("demolition uses a separate press and discards approval when aim changes",()=>{
  const ghost=Object.create(EquipmentGhost.prototype)
  let checks=0,removals=0
  ghost.active={demolition:true,approved:false}
  ghost.checkDemolition=()=>checks++
  ghost.demolish=()=>removals++
  ghost.frame=()=>{}
  ghost.toolAction()
  assert.equal(checks,1);assert.equal(removals,0)
  ghost.active.approved=true
  ghost.frame=()=>{ghost.active.approved=false}
  ghost.toolAction()
  assert.equal(checks,2);assert.equal(removals,0)
  ghost.active.approved=true
  ghost.frame=()=>{}
  ghost.toolAction()
  assert.equal(removals,1)
})
