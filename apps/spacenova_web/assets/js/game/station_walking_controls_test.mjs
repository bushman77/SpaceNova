import test from "node:test"
import assert from "node:assert/strict"
import {stationAxes, StationWalkingControls} from "./station_walking_controls.mjs"

test("WASD and arrow keys yield only movement intentions", () => {
  assert.deepEqual(stationAxes(new Set(["KeyW", "KeyD"])),
    {forward: 1, strafe: 1, turn: 0})
  assert.deepEqual(stationAxes(new Set(["KeyW", "KeyS"])),
    {forward: 0, strafe: 0, turn: 0})
})

test("capture docked keys, leave flight keys untouched, neutralize on blur", () => {
  let active = false
  const commands = []
  const controls = new StationWalkingControls({active: () => active,
    canvas: null, win: {},
    sendWalk: x => commands.push(x), sendLook: () => {}})
  const key = code => ({code, target: {},
    preventDefault() {this.prevented = true},
    stopImmediatePropagation() {this.stopped = true}})
  assert.equal(controls.key(key("KeyW"), true), false)
  active = true
  const pressed = key("KeyW")
  assert.equal(controls.key(pressed, true), true)
  assert.equal(pressed.prevented, true)
  assert.deepEqual(commands.at(-1), {forward: 1, strafe: 0, turn: 0})
  controls.release()
  assert.deepEqual(commands.at(-1), {forward: 0, strafe: 0, turn: 0})
})

test("mouse look sends bounded yaw increments, not coordinates", () => {
  const turns = []
  const controls = new StationWalkingControls({active: () => true,
    canvas: null, win: {}, sendWalk: () => {},
    sendLook: x => turns.push(x)})
  controls.pendingLook = 0.9
  controls.flushLook(100)
  assert.equal(turns[0].delta_yaw, 0.35)
  assert.equal(controls.pendingLook, 0)
  controls.flushLook(200)
  assert.equal(turns.length, 1)
})

test("vertical-only pointer motion sends pitch with normal mouse direction", () => {
  const turns = [], handlers = {}, docHandlers = {}
  const canvas = {addEventListener() {}}
  let now = 100
  const doc = {pointerLockElement: canvas,
    addEventListener: (name, fn) => {docHandlers[name] = fn}}
  const win = {document: doc, performance: {now: () => now},
    addEventListener: (name, fn) => {handlers[name] = fn}}
  const controls = new StationWalkingControls({active: () => true,
    canvas, win, sendWalk: () => {}, sendLook: x => turns.push(x)}).start()
  handlers.mousemove({movementX: 0, movementY: -40})
  assert.deepEqual(turns[0], {delta_yaw: 0, delta_pitch: 0.1})
  now = 150
  handlers.mousemove({movementX: 0, movementY: 1000})
  assert.deepEqual(turns[1], {delta_yaw: 0, delta_pitch: -0.35})
  now = 151
  handlers.mousemove({movementX: 0, movementY: -20})
  controls.release()
  controls.frame(200)
  assert.equal(turns.length, 2)
  now = 152
  handlers.mousemove({movementX: 0, movementY: -20})
  doc.pointerLockElement = null
  docHandlers.pointerlockchange()
  controls.frame(300)
  assert.equal(turns.length, 2)
})


test("analog movement merges with keyboard and releases only the gamepad", () => {
  const moves = [], looks = []
  const controls = new StationWalkingControls({active:()=>true,canvas:null,win:{},sendWalk:x=>moves.push(x),sendLook:x=>looks.push(x)})
  controls.setGamepadInput({forward:0.4,strafe:-0.5,turn:0.3,pitch:-0.5})
  assert.deepEqual(moves.at(-1), {forward:0.4,strafe:-0.5,turn:0.3})
  controls.held.add("KeyW")
  controls.emit()
  assert.equal(moves.at(-1).forward,1)
  controls.frame(100)
  controls.frame(140)
  assert.ok(looks.at(-1).delta_pitch < 0)
  controls.clearGamepadInput()
  assert.deepEqual(moves.at(-1), {forward:1,strafe:0,turn:0})
  controls.release()
  assert.deepEqual(moves.at(-1), {forward:0,strafe:0,turn:0})
  controls.frame(200)
  assert.equal(looks.length,1)
})

test("held click does not block movement or aiming before and after pointer lock",()=>{
  const handlers={}, docHandlers={}, canvasHandlers={}, moves=[], looks=[]
  const canvas={addEventListener:(n,fn)=>canvasHandlers[n]=fn,requestPointerLock:()=>Promise.resolve()}
  const doc={pointerLockElement:null,addEventListener:(n,fn)=>docHandlers[n]=fn}
  const win={document:doc,performance:{now:()=>100},addEventListener:(n,fn)=>{(handlers[n]??=[]).push(fn)}}
  const controls=new StationWalkingControls({active:()=>true,immediateLook:()=>true,canvas,win,
    sendWalk:x=>moves.push(x),sendLook:x=>looks.push(x)}).start()
  canvasHandlers.pointerdown({button:0,buttons:1,clientX:200,clientY:200})
  controls.key({code:"KeyW",target:{}},true)
  handlers.mousemove[0]({target:canvas,buttons:1,clientX:220,clientY:180})
  assert.deepEqual(moves.at(-1),{forward:1,strafe:0,turn:0})
  assert.deepEqual(looks.at(-1),{delta_yaw:.05,delta_pitch:.05})
  doc.pointerLockElement=canvas;docHandlers.pointerlockchange()
  handlers.mousemove[0]({target:canvas,buttons:1,movementX:40,movementY:20})
  assert.deepEqual(looks.at(-1),{delta_yaw:.1,delta_pitch:-.05})
  assert.equal(controls.held.has("KeyW"),true)
  canvasHandlers.pointerdown({button:0,buttons:1})
  controls.key({code:"KeyD",target:{}},true)
  assert.deepEqual(moves.at(-1),{forward:1,strafe:1,turn:0})
  controls.release()
  assert.deepEqual(moves.at(-1),{forward:0,strafe:0,turn:0})
})
