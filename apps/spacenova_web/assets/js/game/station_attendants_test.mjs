import test from "node:test"
import assert from "node:assert/strict"
import {nearestStationAttendant} from "./station_attendants.mjs"

const npcs = [
  {id: "repair", room_id: "repair_bay", x: -49, z: -143},
  {id: "trade", room_id: "trade_exchange", x: 49, z: -143},
  {id: "missions", room_id: "mission_office", x: -16, z: -211},
]

test("only an attendant in the current room and physical range is prompted", () => {
  assert.equal(nearestStationAttendant(
    {room_id: "concourse", x: 49, z: -143}, npcs), null)
  assert.equal(nearestStationAttendant(
    {room_id: "trade_exchange", x: 49, z: -135}, npcs)?.id, "trade")
  assert.equal(nearestStationAttendant(
    {room_id: "trade_exchange", x: 49, z: -125}, npcs), null)
  assert.equal(nearestStationAttendant(
    {room_id: "mission_office", x: -16, z: -202}, npcs)?.id, "missions")
  assert.equal(nearestStationAttendant(null, npcs), null)
})

test("the local helper cannot turn a forged other-room contact into an interaction", () => {
  assert.equal(nearestStationAttendant(
    {room_id: "outfitting", x: -49, z: -143}, npcs), null)
  assert.equal(nearestStationAttendant(
    {room_id: "repair_bay", x: -49, z: -143}, npcs)?.id, "repair")
})

test("Gateway posts have a short reach and keep the shuttle available at spawn", () => {
  const pad = {room_id:"earth_surface", x:0, z:0}
  const shuttle = {...pad, id:"return_shuttle"}
  const yard = {...pad, id:"yard_supervisor", x:-8, talk_radius:3.5}
  const crew = [shuttle, yard]
  assert.equal(nearestStationAttendant({...pad,z:8}, crew), shuttle)
  assert.equal(nearestStationAttendant({...pad,x:-4.49}, crew), shuttle)
  assert.equal(nearestStationAttendant({...pad,x:-4.5}, crew), yard)
  assert.equal(nearestStationAttendant({...pad,x:-5}, crew, 2), null)
  assert.equal(nearestStationAttendant({...pad,x:-8}, [{...yard,talk_radius:NaN}]), null)
})
