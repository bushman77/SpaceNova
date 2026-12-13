import test from "node:test"
import assert from "node:assert/strict"
import {doorSample,doorFraction} from "./ai3d_door_interpolation.mjs"

test("door samples interpolate between snapshots, including reversal, without predicting",()=>{
  let s=doorSample(null,0,0)
  s=doorSample(s,.2,100)
  assert.equal(doorFraction(s,100),0)
  assert.equal(doorFraction(s,150),.1)
  assert.equal(doorFraction(s,200),.2)
  assert.equal(doorFraction(s,1000),.2)
  s=doorSample(s,.4,200)
  assert.ok(Math.abs(doorFraction(s,250)-.3)<1e-9)
  const reversed=doorSample(s,.1,250)
  assert.ok(Math.abs(doorFraction(reversed,250)-.3)<1e-9)
  assert.ok(Math.abs(doorFraction(reversed,275)-.2)<1e-9)
  assert.equal(doorFraction(reversed,400),.1)
  assert.equal(doorSample(reversed,.1,500),reversed)
})
