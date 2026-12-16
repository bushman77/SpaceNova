import test from "node:test"
import assert from "node:assert/strict"
import {aimedMineral,depositHit,sameDeposit,viewDirection,CutterTrigger,miningTransition,cutterBeamEnd} from "./surface_cutter.mjs"

const pose={x:0,y:0,z:0,yaw:0,pitch:-.35}
const deposit=(id,x,z)=>({id,method:"cut",x,y:0,z,target_height:.70,target_radius:.60,generation:0})

test("cutter chooses the nearest intersected deposit, not loose stones or behind the player",()=>{
  const rock=deposit("rock",0,-3), ore=deposit("ore",.2,-2)
  const loose={...deposit("loose",0,-1),method:"hand"}
  const behind=deposit("behind",0,2)
  assert.equal(aimedMineral([rock,ore,loose,behind],pose),ore)
  assert.equal(aimedMineral([behind,loose],pose),null)
  assert.equal(aimedMineral([rock],{...pose,yaw:Math.PI/2}),null)
  assert.equal(aimedMineral([deposit("far",0,-4.01)],pose),null)
  assert.equal(aimedMineral([rock],{...pose,yaw:NaN}),null)
})
test("vertical aiming must intersect the deposit, and the beam ends at the hit",()=>{
  const rock=deposit("rock",0,-3)
  assert.equal(depositHit(rock,{...pose,pitch:.6}),null)
  assert.equal(depositHit(rock,{...pose,pitch:0}),null)
  const hit=depositHit(rock,pose)
  assert.ok(hit&&hit.distance>0&&hit.distance<3.5)
  const radial=Math.hypot(hit.x-rock.x,hit.y-.7,hit.z-rock.z)
  assert.ok(Math.abs(radial-.60)<1e-8)
  assert.ok(viewDirection(pose).y<0)
  assert.equal(depositHit(deposit("too-close",0,-.2),pose),null)
})
test("a replacement generation cannot continue an old cut",()=>{
  const node={id:"rock",generation:0}
  assert.equal(sameDeposit(node,{...node}),true)
  assert.equal(sameDeposit(node,{...node,generation:1}),false)
  assert.equal(sameDeposit(node,null),false)
})

test("fire persists independently of aim and releasing one source preserves another",()=>{
  const trigger=new CutterTrigger()
  const rock=deposit("rock",0,-3), hit=depositHit(rock,pose)
  trigger.hold("mouse-left")
  assert.equal(miningTransition(null,null,trigger.held),"idle")
  const air=cutterBeamEnd(pose,null)
  assert.ok(Math.abs(Math.hypot(air.x-pose.x,air.y-pose.y-1.7,air.z-pose.z)-4)<1e-8)
  assert.equal(miningTransition(null,rock,trigger.held),"start")
  assert.equal(cutterBeamEnd(pose,hit),hit)
  assert.equal(miningTransition(rock,null,trigger.held),"cancel")
  assert.equal(trigger.held,true)
  assert.equal(miningTransition(null,rock,trigger.held),"start")
  assert.equal(miningTransition(rock,{...rock,generation:1},trigger.held),"replace")
  trigger.hold("gamepad")
  trigger.release("mouse-left")
  assert.equal(miningTransition(rock,rock,trigger.held),"keep")
  trigger.release("gamepad")
  assert.equal(miningTransition(rock,rock,trigger.held),"cancel")
  trigger.hold("keyboard");trigger.clear()
  assert.equal(trigger.held,false)
})
