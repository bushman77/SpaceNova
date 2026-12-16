import test from "node:test"
import assert from "node:assert/strict"
import {FlightControls} from "./flight_controls.mjs"
import {NativeFlightGamepad, flightGamepadInput, stationGamepadInput, dialogueGamepadInput} from "./native_flight_gamepad.mjs"
import {StationWalkingControls} from "./station_walking_controls.mjs"

test("native mapping preserves analog attitude and trigger direction", () => {
  assert.deepEqual(flightGamepadInput({left_x:0.02,left_y:-0.05}), {yaw:0,pitch:-0,roll:0,throttle:0,fire:false})
  const sample = flightGamepadInput({left_x:0.5,left_y:-1,rb:true,rt:0.6})
  assert.ok(sample.yaw > 0 && sample.yaw < 0.5)
  assert.equal(sample.pitch,-1)
  assert.equal(sample.roll,1)
  assert.ok(sample.throttle > 0 && sample.throttle < 1)
})

test("native samples arm on neutral, fly, retain throttle, and clear on disconnect", async () => {
  let time = 0, active = true, sample = {connected:true,id:"0"}
  const sent = []
  const controls = new FlightControls({now:()=>time,active:()=>active,send:x=>sent.push(x)})
  const pad = new NativeFlightGamepad({controls,read:()=>sample,now:()=>time})
  await pad.tick(time)
  sample = {...sample,left_x:0.6,rb:true,rt:1}
  await pad.tick(time+=30)
  assert.ok(controls.axes().yaw > 0)
  assert.equal(controls.axes().roll,1)
  assert.equal(controls.throttle,0.1)
  sample = {connected:false}
  await pad.tick(time+=30)
  assert.deepEqual(controls.axes(),{yaw:0,pitch:0,roll:0})
  assert.equal(controls.throttle,0.1)
  sample = {connected:true,id:"0",left_x:1}
  await pad.tick(time+=30)
  assert.equal(controls.axes().yaw,0)
  active = false
  pad.tick(time+=30)
  assert.equal(pad.armed,false)
  assert.ok(sent.length >= 2)
})


test("R3 fires only after neutral arming and stops on release, focus loss or stale input", async () => {
  let time = 0, focused = true
  let sample = {connected:true,id:"0",r3:true}
  const controls = new FlightControls({now:()=>time,send:()=>{}})
  const pad = new NativeFlightGamepad({controls,read:()=>sample,focused:()=>focused,now:()=>time})
  await pad.tick(time)
  assert.equal(pad.isFiring(),false)
  sample.r3 = false
  await pad.tick(time+=30)
  sample.r3 = true
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),true)
  sample.r3 = false
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),false)
  sample.r3 = true
  await pad.tick(time+=30)
  focused = false
  pad.tick(time+=30)
  assert.equal(pad.isFiring(),false)
  focused = true
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),false)
  sample.r3 = false
  await pad.tick(time+=30)
  sample.r3 = true
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),true)
  time += 150
  assert.equal(pad.isFiring(),false)
  await pad.tick(time)
  assert.equal(pad.isFiring(),false)
})

test("R3 laser hold clears on controller disconnect", async () => {
  let time = 0
  let sample = {connected:true,id:"0",r3:false}
  const controls = new FlightControls({now:()=>time,send:()=>{}})
  const pad = new NativeFlightGamepad({controls,read:()=>sample,now:()=>time})
  await pad.tick(time)
  sample = {...sample,r3:true}
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),true)
  sample = {connected:false}
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),false)
})


test("only the right stick click fires lasers", () => {
  assert.equal(flightGamepadInput({l3:true,r3:false}).fire,false)
  assert.equal(flightGamepadInput({l3:false,r3:true}).fire,true)
  assert.equal(flightGamepadInput({l3:true,r3:true}).fire,true)
})


test("docking automatically switches to walking and disarms held inputs", async () => {
  let time = 0, docked = false
  let sample = {connected:true,id:"0"}
  const moves = [], flights = [], looks = []
  const controls = new FlightControls({now:()=>time,active:()=>!docked,send:x=>flights.push(x)})
  const walking = new StationWalkingControls({active:()=>docked,canvas:null,win:{},sendWalk:x=>moves.push(x),sendLook:x=>looks.push(x)})
  const pad = new NativeFlightGamepad({controls,walking,read:()=>sample,now:()=>time})
  await pad.tick(time)
  sample = {...sample,left_y:1,r3:true}
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),true)
  docked = true
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),false)
  assert.equal(moves.length,0)
  sample = {connected:true,id:"0"}
  await pad.tick(time+=30)
  sample = {...sample,left_y:0.6,left_x:0.4,right_x:1,right_y:0.7}
  await pad.tick(time+=30)
  assert.deepEqual(moves.at(-1), {forward:stationGamepadInput(sample).forward,strafe:1,turn:stationGamepadInput(sample).turn})
  assert.equal(pad.isFiring(),false)
  walking.frame(time)
  walking.frame(time+=40)
  assert.ok(looks.at(-1).delta_pitch > 0)
  sample = {connected:false}
  await pad.tick(time+=30)
  assert.deepEqual(moves.at(-1), {forward:0,strafe:0,turn:0})
  const lookCount = looks.length
  walking.frame(time+=50)
  assert.equal(looks.length,lookCount)
  docked = false
  sample = {connected:true,id:"0"}
  await pad.tick(time+=30)
  sample = {...sample,r3:true}
  await pad.tick(time+=30)
  assert.equal(pad.isFiring(),true)
})


test("R3 opens dialogue only on a walking press; dialogue owns input until closed", async () => {
  let time = 0, open = false, interactions = 0
  let sample = {connected:true,id:"0"}
  const moves = [], menu = []
  const controls = new FlightControls({now:()=>time,active:()=>false,send:()=>{}})
  const walking = new StationWalkingControls({active:()=>!open,canvas:null,win:{},sendWalk:x=>moves.push(x),sendLook:()=>{}})
  const dialogue = {active:()=>open,reset:()=>{},input:x=>menu.push(x)}
  const pad = new NativeFlightGamepad({controls,walking,dialogue,read:()=>sample,now:()=>time,
    onInteract:()=>{interactions++;open=true}})
  await pad.tick(time)
  sample.r3 = true
  await pad.tick(time+=30)
  assert.equal(interactions,1)
  await pad.tick(time+=30)
  assert.equal(menu.length,0)
  sample.r3 = false
  await pad.tick(time+=30)
  sample.dpad_down = true
  await pad.tick(time+=30)
  assert.equal(menu.at(-1).direction,1)
  assert.equal(pad.isFiring(),false)
  sample.dpad_down = false
  sample.a = true
  await pad.tick(time+=30)
  assert.equal(menu.at(-1).confirm,true)
  assert.equal(interactions,1)
  assert.deepEqual(moves.at(-1),{forward:0,strafe:0,turn:0})
})

test("dialogue maps Gilrs upward stick and D-pad to previous choice", () => {
  assert.equal(dialogueGamepadInput({left_y:1}).direction,-1)
  assert.equal(dialogueGamepadInput({left_y:-1}).direction,1)
  assert.equal(dialogueGamepadInput({dpad_up:true}).direction,-1)
  assert.equal(dialogueGamepadInput({dpad_down:true}).direction,1)
  assert.equal(dialogueGamepadInput({left_y:0.3}).direction,0)
})

test("on-foot layout independently maps physical stick axes and preserves flight",()=>{
  assert.deepEqual(stationGamepadInput({left_x:1}),{forward:0,strafe:0,turn:1,pitch:0})
  assert.deepEqual(stationGamepadInput({right_x:1}),{forward:0,strafe:1,turn:0,pitch:0})
  assert.deepEqual(stationGamepadInput({left_y:1,right_y:-1}),{forward:1,strafe:0,turn:0,pitch:-1})
  assert.deepEqual(stationGamepadInput({left_x:1,right_y:-1},"right_turn"),{forward:0,strafe:1,turn:0,pitch:-1})
  assert.deepEqual(stationGamepadInput({right_x:1,left_y:1},"right_turn"),{forward:1,strafe:0,turn:1,pitch:0})
  assert.equal(flightGamepadInput({left_x:1,right_x:-1}).yaw,1)
})

test("preferred horizontal axes never cross-couple turn and strafe",()=>{
  assert.deepEqual(stationGamepadInput({left_x:-1}),{forward:0,strafe:0,turn:-1,pitch:0})
  assert.deepEqual(stationGamepadInput({right_x:-1}),{forward:0,strafe:-1,turn:0,pitch:0})
})

test("walking cutter trigger remains independent of movement and dialogue",async()=>{
  let time=0,focused=true,sample={connected:true,id:"0",rt:1},interactions=0
  const moves=[]
  const controls=new FlightControls({now:()=>time,active:()=>false,send:()=>{}})
  const walking=new StationWalkingControls({active:()=>true,canvas:null,win:{},
    sendWalk:x=>moves.push(x),sendLook:()=>{}})
  const pad=new NativeFlightGamepad({controls,walking,read:()=>sample,now:()=>time,
    focused:()=>focused,onInteract:()=>interactions++})
  await pad.tick(time)
  assert.equal(pad.isWalkingFiring(),false)
  sample.rt=0
  await pad.tick(time+=30)
  sample={...sample,rt:1,left_y:1,right_x:.6}
  await pad.tick(time+=30)
  assert.equal(pad.isWalkingFiring(),true)
  assert.equal(pad.isFiring(),false)
  assert.equal(moves.at(-1).forward,1)
  assert.ok(moves.at(-1).strafe>0)
  sample.rt=0;sample.rb=true
  await pad.tick(time+=30)
  assert.equal(pad.isWalkingFiring(),true)
  sample.rb=false;sample.r3=true
  await pad.tick(time+=30)
  assert.equal(pad.isWalkingFiring(),false)
  assert.equal(interactions,1)
  sample.r3=false;sample.rt=1
  await pad.tick(time+=30)
  assert.equal(pad.isWalkingFiring(),true)
  focused=false;pad.tick(time+=30)
  assert.equal(pad.isWalkingFiring(),false)
})
