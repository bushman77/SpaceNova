import test from "node:test"
import assert from "node:assert/strict"
import {atlasView,atlasPoint,atlasWorld,atlasZoom,atlasPan,shuttleDirection} from "./surface_atlas.mjs"

test("full region fits and only a small edge margin can be exposed",()=>{
  assert.deepEqual(atlasView(2000,-1000,16000),{x:800,z:-800,span:16000})
  assert.deepEqual(atlasView(-2000,1000,16000),{x:-800,z:800,span:16000})
  assert.deepEqual(atlasView(-0,-0,4000),{x:0,z:0,span:4000})
  assert.deepEqual(atlasPoint(atlasView(0,0,16000),-8000,-8000,640),{x:0,y:0})
  assert.deepEqual(atlasPoint(atlasView(0,0,16000),8000,8000,640),{x:640,y:640})
  assert.deepEqual(atlasView(9000,-9000,10),{x:7550,z:-7550,span:1000})
})
test("zoom preserves the cursor world location away from edges",()=>{
  const v=atlasView(0,0,8000),w=atlasWorld(v,480,160,640)
  const next=atlasZoom(v,.5,.75,.25)
  assert.deepEqual(atlasWorld(next,480,160,640),w)
  assert.equal(atlasZoom(next,.001).span,1000)
  assert.equal(atlasZoom(next,100).span,16000)
})
test("drag moves the map in pointer direction and clamps its center",()=>{
  const v=atlasView(0,0,4000)
  assert.deepEqual(atlasPan(v,160,-160,640),{x:-1000,z:1000,span:4000})
  assert.equal(atlasPan(v,99999,0,640).x,-6200)
  const full=atlasView(0,0,16000)
  const moved=atlasPan(full,20,-20,640)
  assert.deepEqual(moved,{x:-500,z:500,span:16000})
  assert.deepEqual(atlasPoint(moved,0,0,640),{x:340,y:300})
  assert.deepEqual(atlasPan(moved,-20,20,640),full)
  assert.deepEqual(atlasPan(full,99999,-99999,640),{x:-800,z:800,span:16000})
})
test("shuttle bearing agrees with north-zero clockwise heading",()=>{
  assert.equal(shuttleDirection({x:0,z:500}).bearing,0)
  assert.equal(shuttleDirection({x:-500,z:0}).bearing,90)
  assert.equal(shuttleDirection({x:0,z:-500}).bearing,180)
  assert.equal(shuttleDirection({x:500,z:0}).bearing,270)
  assert.equal(shuttleDirection({x:300,z:400}).distance,500)
  assert.equal(shuttleDirection({x:0,z:0}).bearingText,"HERE")
})
