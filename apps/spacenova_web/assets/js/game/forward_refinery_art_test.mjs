import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {REFINERY_ROOMS, refineryRoomAt, refineryGeometry, stationLayout} from "./forward_refinery_art.mjs"

test("Earth selects a refinery while legacy stations retain their own geometry", () => {
  assert.equal(stationLayout("sol:base:earth"), "refinery")
  assert.equal(stationLayout("sol:base:mercury"), "starbase")
  assert.equal(stationLayout("sol:starbase:green"), "starbase")
  assert.equal(refineryRoomAt(0,43), "main_hangar")
  assert.equal(refineryRoomAt(14,30), "main_hangar")
  assert.equal(refineryRoomAt(0,-115), "shuttle_bay")
})

test("industrial visual topology matches the server's authoritative room bounds", () => {
  const source = readFileSync(new URL("../../../../core/lib/core/world/station_interior.ex", import.meta.url), "utf8")
  const block = source.match(/@refinery_rooms \[([\s\S]*?)\n  \]/)[1]
  const rows = [...block.matchAll(/\{"([^"]+)",\s*([\d.-]+),\s*([\d.-]+),\s*([\d.-]+),\s*([\d.-]+)\}/g)]
    .map(m => [m[1], ...m.slice(2).map(Number)])
  assert.deepEqual(rows, REFINERY_ROOMS)
})

test("floor slabs cover rooms without overlapping and doors have no perimeter wall", () => {
  const {floors,walls} = refineryGeometry()
  const area = (a,b) => Math.min(a[1],b[1])-Math.max(a[0],b[0]) > 0 &&
    Math.min(a[3],b[3])-Math.max(a[2],b[2]) > 0
  for(let i=0;i<floors.length;i++)
    for(let j=i+1;j<floors.length;j++) assert.equal(area(floors[i],floors[j]),false)
  const wallAt = (axis,fixed,along) => walls.some(w =>
    w.axis===axis && w.fixed===fixed && w.from<along && w.to>along)
  assert.equal(wallAt("x",-35,0),false)
  assert.equal(wallAt("x",-35,20),true)
  assert.equal(wallAt("z",-8,-52),false)
  assert.equal(wallAt("z",-8,-61),true)
  for(const [l,r,b,f] of floors) assert.ok(refineryRoomAt((l+r)/2,(b+f)/2))
})
