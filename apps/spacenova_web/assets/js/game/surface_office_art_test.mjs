import test from "node:test"
import assert from "node:assert/strict"
import {surfaceOfficeArt} from "./surface_office_art.mjs"

const facility_id="sol:surface:earth:continental_gateway:freight_office"
const box=(kind,x,z,base_m,width_m,depth_m,height_m)=>
  ({facility_id,kind,x,z,base_m,width_m,depth_m,height_m})
const roof=box("roof",60,35,16,20,30,.3)
const counter=box("counter",61.5,27.5,0,3,7,4.5)
const workstation=box("workstation",62,42,0,4,4,4)

test("office furnishings add bounded desk detail and clear overhead lighting",()=>{
  const parts=surfaceOfficeArt([roof,counter,workstation])
  assert.equal(parts.filter(p=>p.role==="floor").length,1)
  assert.equal(parts.filter(p=>p.role==="terminal_screen").length,2)
  for(const p of parts){
    assert.ok(p.x-p.width_m/2>=50 && p.x+p.width_m/2<=70)
    assert.ok(p.z-p.depth_m/2>=20 && p.z+p.depth_m/2<=50)
    assert.ok(p.base_m>=0 && p.base_m+p.height_m<=16)
    if(["desktop","desk_accent","terminal_base","terminal_screen"].includes(p.role)){
      assert.ok([counter,workstation].some(b=>
        Math.abs(p.x-b.x)+p.width_m/2<=b.width_m/2+1e-8 &&
        Math.abs(p.z-b.z)+p.depth_m/2<=b.depth_m/2+1e-8))
    }
  }
})

test("no office interior is invented without the actual furnished layout",()=>{
  assert.deepEqual(surfaceOfficeArt([]),[])
  assert.deepEqual(surfaceOfficeArt([roof,counter]),[])
  assert.deepEqual(surfaceOfficeArt([roof,counter,workstation].map(b=>({...b,facility_id:"unknown"}))),[])
})
