import test from "node:test"
import assert from "node:assert/strict"
import {nearestGroundDoor,dispatchGroundInteraction} from "./ground_interaction.mjs"
test("door interaction uses the closest swept bounds in reach only",()=>{
  const door={kind:"door",facility_id:"entrance",x:3,z:0,width_m:2,depth_m:1}
  const pose={room_id:"earth_surface",x:0,z:0}
  assert.equal(nearestGroundDoor(pose,[door]),door)
  assert.equal(nearestGroundDoor({...pose,x:-1},[door]),null)
  assert.equal(nearestGroundDoor({...pose,room_id:"hangar"},[door]),null)
  assert.equal(nearestGroundDoor(pose,[{...door,kind:"wall"}]),null)
})
test("a shared interaction dispatches only one action, preferring NPC then door",()=>{
  const actions=[]
  const options={npc:{id:"npc"},door:{facility_id:"door"},talk:()=>actions.push("talk"),openDoor:()=>actions.push("door"),gather:()=>Boolean(actions.push("gather"))}
  assert.equal(dispatchGroundInteraction(options),true)
  assert.deepEqual(actions,["talk"])
  dispatchGroundInteraction({...options,npc:null})
  assert.deepEqual(actions,["talk","door"])
  dispatchGroundInteraction({...options,npc:null,door:null})
  assert.deepEqual(actions,["talk","door","gather"])
})
