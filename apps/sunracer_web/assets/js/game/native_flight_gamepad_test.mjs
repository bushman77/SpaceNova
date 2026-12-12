import test from "node:test"
import assert from "node:assert/strict"
import {FlightControls} from "./flight_controls.mjs"
import {NativeFlightGamepad, flightGamepadInput} from "./native_flight_gamepad.mjs"

test("native mapping preserves analog attitude and trigger direction", () => {
  assert.deepEqual(flightGamepadInput({left_x:0.02,left_y:-0.05}), {yaw:0,pitch:-0,roll:0,throttle:0})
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
