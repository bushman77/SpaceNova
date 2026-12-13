import test from "node:test"
import assert from "node:assert/strict"
import {atlasFacilities} from "./surface_atlas_facilities.mjs"
const prefix="sol:surface:earth:continental_gateway:"
const box={kind:"roof",facility_id:prefix+"freight_office",x:60,z:35,width_m:20,depth_m:30,base_m:16,height_m:.3}
test("atlas labels only commissioned facilities, with verified roof dimensions",()=>{
  const depot={...box,facility_id:prefix+"freight_depot",z:-40,depth_m:40}
  const list=atlasFacilities([box,depot,{...box,kind:"wall"},box,{...box,facility_id:prefix+"future_city"}])
  assert.deepEqual(list.map(f=>[f.label,f.x,f.z,f.width,f.depth,f.restricted]),
    [["INSPECTION OFFICE",60,35,20,30,false],["FREIGHT DEPOT",60,-40,20,40,true]])
  assert.deepEqual(atlasFacilities([]),[])
})
