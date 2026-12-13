import {test} from "node:test"
import assert from "node:assert/strict"
import {FlightControls} from "./flight_controls.mjs"

function fixture() {
  let time = 0, active = true
  const sent = []
  const controls = new FlightControls({send: value => sent.push(value),
    active: () => active, now: () => time})
  return {controls, sent, at: value => {time = value},
    enable: value => {active = value}}
}
const key = code => ({code, preventDefault() {}})
const neutral = {yaw: 0, pitch: 0, roll: 0}

test("proportional attitude uses the existing payload and normal turn profile", () => {
  const {controls, sent} = fixture()
  controls.setGamepadSteering({yaw: 0.35, pitch: -0.2, roll: 2})
  assert.deepEqual(controls.axes(), {yaw: 0.35, pitch: -0.2, roll: 1})
  assert.deepEqual(sent.at(-1), {throttle: 0, mode: "cruise", mouse_steering: false,
    yaw: 0.35, pitch: -0.2, roll: 1})
})
test("keyboard and mouse retain precedence; releasing restores controller input", () => {
  const {controls} = fixture()
  controls.setGamepadSteering({yaw: 0.4, pitch: 0.3, roll: 0.2})
  controls.setMouseSteering({yaw: -0.5})
  controls.keyDown(key("KeyD"))
  assert.equal(controls.axes().yaw, 1)
  controls.keyUp(key("KeyD"))
  assert.equal(controls.axes().yaw, -0.5)
  controls.clearMouseSteering()
  assert.equal(controls.axes().yaw, 0.4)
})
test("motion is coalesced, individual axis release bypasses rate cap", () => {
  const {controls, sent, at} = fixture()
  controls.setGamepadSteering({yaw: 0.2, pitch: 0.4})
  at(5)
  controls.setGamepadSteering({yaw: 0.4, pitch: 0.4})
  assert.equal(sent.length, 1)
  at(25)
  controls.heartbeat(25)
  assert.equal(sent.at(-1).yaw, 0.4)
  at(26)
  controls.setGamepadSteering({yaw: 0, pitch: 0.4})
  assert.equal(sent.at(-1).yaw, 0)
  assert.equal(sent.at(-1).pitch, 0.4)
})
test("held input refreshes heartbeat and stale transport clears attitude", () => {
  const {controls, sent, at} = fixture()
  controls.setGamepadSteering({yaw: 0.5})
  at(200)
  controls.setGamepadSteering({yaw: 0.5})
  at(301)
  controls.heartbeat(301)
  assert.equal(sent.length, 2)
  at(450)
  controls.heartbeat(450)
  assert.deepEqual(controls.axes(), neutral)
  assert.equal(sent.at(-1).yaw, 0)
})
test("inactive flight, reset and release clear controller state without canceling autopilot", () => {
  const {controls, sent, enable, at} = fixture()
  controls.setGamepadSteering({yaw: 0.5})
  enable(false)
  at(1)
  controls.heartbeat(1)
  controls.setGamepadSteering({yaw: 1})
  assert.deepEqual(controls.axes(), neutral)
  assert.equal(sent.length, 1)
  enable(true)
  controls.setGamepadSteering({yaw: 0.5})
  controls.resetThrottle()
  assert.deepEqual(controls.axes(), neutral)
  assert.equal(sent.length, 2)
  controls.setGamepadSteering({roll: 1})
  controls.release()
  assert.deepEqual(controls.axes(), neutral)
  assert.equal(sent.at(-1).roll, 0)
})
test("manual neutral key and explicit disconnect clear gamepad attitude", () => {
  const {controls, sent} = fixture()
  controls.setGamepadSteering({yaw: 1})
  controls.keyDown(key("KeyF"))
  assert.deepEqual(controls.axes(), neutral)
  controls.setGamepadSteering({pitch: 1})
  controls.clearGamepadSteering()
  assert.equal(sent.at(-1).pitch, 0)
})
