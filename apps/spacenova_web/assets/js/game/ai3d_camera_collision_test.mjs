import test from "node:test"
import assert from "node:assert/strict"
import {parseGatewayCameraCollision,gatewayCameraSegmentClear} from "./ai3d_camera_collision.mjs"
import {surfaceCameraSegmentClear} from "./surface_structure_boxes.mjs"

const ids=["terminal","freight","inspection","power","habitation","research"]
const digest="0123456789abcdef"
const bounds=Object.fromEntries(ids.map((id,i)=>[id,[i*10,0,i*10+8,8]]))
const contract={digest,bounds,walkable:true}
const rows=ids.map((id,i)=>[id,i*10,-8,i*10+8,0].join("\t"))
const walls=ids.flatMap((id,i)=>[
  ["wall",id,i*10,-.3,i*10+3,0],
  ["wall",id,i*10+5,-.3,i*10+8,0],
  ["wall",id,i*10,-8,i*10+8,-7.7],
].map(row=>row.join("\t")))
const text=["ai3d_gateway_v2\t"+digest,...rows,...walls].join("\n")

test("camera interpolates through the entrance and room, but not actual walls",()=>{
  const rects=parseGatewayCameraCollision(text,contract)
  assert.ok(rects)
  const marker={kind:"wall",x:4,z:-4,width_m:8,depth_m:8,base_m:0,height_m:5}
  assert.equal(surfaceCameraSegmentClear([marker],4,.5,4,-.2),false)
  assert.equal(gatewayCameraSegmentClear(rects,4,.5,4,-.2),true)
  assert.equal(gatewayCameraSegmentClear(rects,4,-2,4,-3),true)
  assert.equal(gatewayCameraSegmentClear(rects,1,.5,1,-.5),false)
  assert.equal(gatewayCameraSegmentClear(rects,4,-7,4,-8),false)
  assert.equal(gatewayCameraSegmentClear(rects,3.2,.5,3.2,-.5),false)
})

test("reject stale, missing, malformed or mismatched local collision",()=>{
  for(const bad of [text.replace(digest,"ffffffffffffffff"),
    text.replace("terminal\t0\t-8\t8\t0","terminal\t0\t-8\t9\t0"),
    text.replace("wall\tterminal\t0\t-0.3\t3\t0","wall\tterminal\t0\t-0.3\t30\t0"),
    ["ai3d_gateway_v2\t"+digest,...rows].join("\n")]){
    assert.equal(parseGatewayCameraCollision(bad,contract),null)
  }
  assert.equal(parseGatewayCameraCollision(text,{...contract,walkable:false}),null)
})
