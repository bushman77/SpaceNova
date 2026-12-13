import test from "node:test"
import assert from "node:assert/strict"
import {surfaceSitePlan} from "./surface_site_art.mjs"

const prefix="sol:surface:earth:continental_gateway:"
const roof=(id,x,z,w,d,h)=>({facility_id:prefix+id,kind:"roof",x,z,width_m:w,depth_m:d,base_m:h,height_m:.3})
const wall=(id,x,z,d,h)=>({facility_id:prefix+id,kind:"wall",x,z,width_m:.4,depth_m:d,base_m:0,height_m:h})
const terminal=[roof("shuttle_terminal",-60,0,20,40,18),
  wall("shuttle_terminal",-50.2,-11.5,17,18),wall("shuttle_terminal",-50.2,11.5,17,18)]
const office=[roof("freight_office",60,35,20,30,16),
  wall("freight_office",50.2,26,12,16),wall("freight_office",50.2,44,12,16)]
const depot=[roof("freight_depot",60,-40,20,40,24),wall("freight_depot",50.2,-40,40,24)]

test("public walks connect actual six-unit entrances to the pad without covering walls",()=>{
  const parts=surfaceSitePlan([...terminal,...office])
  const paths=parts.filter(p=>p.role==="paving")
  assert.equal(paths.length,2)
  assert.deepEqual(paths.map(p=>[p.x,p.z,p.width_m,p.depth_m]),[[-46,0,8,5.6],[46,35,8,5.6]])
  for(const p of parts){
    assert.ok(Math.abs(p.x)-p.width_m/2>=42-1e-6)
    assert.ok(Math.abs(p.x)+p.width_m/2<=50+1e-6)
    assert.ok(p.base_m+p.height_m<=.15)
  }
})

test("closed depot receives only restricted apron markings, no public walkway",()=>{
  const parts=surfaceSitePlan(depot)
  assert.equal(parts.filter(p=>p.role==="restricted_apron").length,1)
  assert.ok(parts.some(p=>p.role==="hazard"))
  assert.ok(parts.every(p=>["restricted_apron","hazard"].includes(p.role)))
})

test("missing, disabled, anonymous or closed public layouts do not invent paths",()=>{
  assert.deepEqual(surfaceSitePlan([]),[])
  assert.deepEqual(surfaceSitePlan([office[0],office[1]]),[])
  assert.deepEqual(surfaceSitePlan([office[0],wall("freight_office",50.2,35,30,16)]),[])
  assert.deepEqual(surfaceSitePlan(terminal.map(({facility_id,...b})=>b)),[])
})
