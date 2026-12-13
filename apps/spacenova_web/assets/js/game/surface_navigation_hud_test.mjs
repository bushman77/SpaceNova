import test from "node:test"
import assert from "node:assert/strict"
import {surfaceHeading,compassTicks,mapPoint,surfaceNavigationPose,buildRelief} from "./surface_navigation_hud.mjs"
import {TERRAIN_DATA_ID} from "./earth_terrain.mjs"

test("server yaw uses north zero and east positive, wrapping across north",()=>{
  for(const [yaw,heading] of [[0,0],[Math.PI/2,90],[Math.PI,180],[-Math.PI/2,270],[2*Math.PI,0]])
    assert.equal(surfaceHeading(yaw),heading)
  assert.equal(surfaceHeading(NaN),null)
  const ticks=compassTicks(-Math.PI/180)
  const north=ticks.find(t=>t.label==="N")
  assert.ok(north.fraction>.5&&north.fraction<.52)
  assert.equal(compassTicks(Math.PI/2).find(t=>t.fraction===.5).label,"E")
})
test("north-up map projects east right, north up and self centre",()=>{
  const pose={x:100,z:200}
  assert.deepEqual(mapPoint(100,200,pose),{x:110,y:110})
  assert.deepEqual(mapPoint(1100,200,pose),{x:220,y:110})
  assert.deepEqual(mapPoint(100,-800,pose),{x:110,y:0})
  assert.equal(mapPoint(NaN,0,pose),null)
})
test("only a joined verified Earth surface pose enables the HUD",()=>{
  const pose={room_id:"earth_surface",x:0,z:8,yaw:0,terrain_data_id:TERRAIN_DATA_ID}
  const client={docked:true,dockedStationId:"sol:surface:earth:arrival_site",channel:{state:"joined"},stationPosition:pose}
  assert.equal(surfaceNavigationPose(client),pose)
  for(const change of [{docked:false},{dockedStationId:"sol:base:earth"},{channel:{state:"closed"}},
    {navComputer:{isOpen:true}},{stationPosition:{...pose,terrain_data_id:"stale"}},
    {stationPosition:{...pose,x:9000}}])
    assert.equal(surfaceNavigationPose({...client,...change}),null)
})
test("relief preserves missing samples and caches only covered local data",()=>{
  let image
  const ctx={createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),putImageData:i=>{image=i}}
  buildRelief(ctx,2,(x,z)=>x<0?null:z)
  assert.equal(image.data[3],0)
  assert.equal(image.data[7],255)
  assert.equal(image.data[11],0)
  assert.equal(image.data[15],255)
})
