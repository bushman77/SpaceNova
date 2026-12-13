import test from "node:test"
import assert from "node:assert/strict"
import {GatewayCombatPublisher, GatewayCombatReceiver} from "./gateway_combat_effects.mjs"

const ray = {from:{x:1,y:2,z:3}, to:{x:4,y:5,z:6}, side:"left", hit:true}
const map = "sol:free_earth"

test("local previews and confirmed hits are visual-only, with no simultaneous duplicate", () => {
  const sender = new GatewayCombatPublisher()
  sender.add([ray], "12", false, 100, 115, true)
  const preview = sender.snapshot(map, 110)
  assert.equal(preview.beams.length, 1)
  assert.equal(preview.beams[0].hit, false)
  assert.equal(preview.beams[0].remaining_ms, 105)
  sender.removePreview(100)
  sender.add([ray], "12", false, 150, 550)
  sender.confirm(true, 150)
  const confirmed = sender.snapshot(map, 160)
  assert.equal(confirmed.beams.length, 1)
  assert.notEqual(confirmed.beams[0].id, preview.beams[0].id)
  assert.equal(confirmed.beams[0].hit, true)
  assert.equal(confirmed.feedback.hit, true)
  assert.equal(sender.snapshot(map, 701).beams.length, 0)
})

test("headset uses local time and repeated frames cannot extend beam or feedback expiry", () => {
  const sender = new GatewayCombatPublisher(), receiver = new GatewayCombatReceiver()
  sender.add([ray], "18", true, 100, 550)
  sender.confirm(false, 100)
  const frame = sender.snapshot(map, 200)
  const first = receiver.apply(frame, map, 10000)
  assert.equal(first.beams[0].expiresAt, 10450)
  assert.equal(first.beams[0].hostile, true)
  assert.equal(first.feedback.hit, false)
  const repeated = receiver.apply(frame, map, 10200)
  assert.equal(repeated.beams[0].expiresAt, 10450)
  assert.equal(repeated.feedback.at, first.feedback.at)
  assert.equal(receiver.apply(frame, map, 10451).beams.length, 0)
  assert.equal(receiver.apply(frame, map, 11501).feedback, null)
  assert.deepEqual(receiver.apply(frame, "other", 11502), {beams:[], feedback:null})
})

test("invalid rays are ignored, array is capped, and rejected previews can be removed", () => {
  const sender = new GatewayCombatPublisher(), receiver = new GatewayCombatReceiver()
  sender.add([{...ray, to:{x:Infinity,y:0}}], "12", false, 100, 115, true)
  assert.equal(sender.snapshot(map, 100).beams.length, 0)
  sender.add(Array.from({length:50}, () => ray), "12", false, 100, 115, true)
  assert.equal(sender.snapshot(map, 100).beams.length, 32)
  sender.removePreview(100)
  assert.equal(sender.snapshot(map, 100).beams.length, 0)
  sender.add([ray], "12", false, 200, 550)
  const frame = sender.snapshot(map, 201)
  frame.beams[0].remaining_ms = 551
  assert.equal(receiver.apply(frame, map, 1000).beams.length, 0)
  sender.clear()
  assert.deepEqual(sender.snapshot(map, 202), {map_id:map, beams:[], feedback:null})
})
