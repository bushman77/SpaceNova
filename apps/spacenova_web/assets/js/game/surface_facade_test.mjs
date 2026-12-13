import test from "node:test"
import assert from "node:assert/strict"
import {facadePlan,facadeStyle} from "./surface_facade.mjs"
import {surfaceCameraSegmentClear} from "./surface_structure_boxes.mjs"

const office = "sol:surface:earth:continental_gateway:freight_office"
const wall = {kind:"wall",facility_id:office,x:50.2,z:26,base_m:0,width_m:.4,depth_m:12,height_m:16}

test("office facade follows its existing wall and cannot fill the doorway", () => {
  const {parts,signs} = facadePlan([wall,{...wall,kind:"roof"}])
  assert.ok(parts.length>3)
  assert.equal(signs.length,1)
  assert.equal(signs[0].text,"FREIGHT INSPECTION")
  for (const p of parts) {
    assert.ok(p.z-p.depth_m/2>=20-1e-9 && p.z+p.depth_m/2<=32+1e-9)
    assert.ok(p.width_m<=wall.width_m+.13+1e-9)
    assert.ok(p.base_m>=0 && p.base_m+p.height_m<=16)
  }
  assert.ok(signs[0].x<50)
})

test("no geometry or labels are invented for anonymous or unknown facilities", () => {
  assert.deepEqual(facadePlan([{...wall,facility_id:undefined},{...wall,facility_id:"unknown"}]),{parts:[],signs:[]})
  assert.equal(facadeStyle("toString"),null)
  assert.deepEqual(facadePlan([]),{parts:[],signs:[]})
})

const depot="sol:surface:earth:continental_gateway:freight_depot"
const front={kind:"wall",facility_id:depot,x:50.2,z:-40,base_m:0,width_m:.4,depth_m:40,height_m:24}
const back={...front,x:69.8}
const roof={kind:"roof",facility_id:depot,x:60,z:-40,base_m:24,width_m:20,depth_m:40,height_m:.3}
const doors=parts=>parts.filter(p=>p.role.startsWith("loading_bay_"))

test("sealed cargo shutter is centered on the pad-facing depot wall only",()=>{
  const boxes=[front,back,roof,wall]
  const before=JSON.stringify(boxes)
  const {parts}=facadePlan(boxes)
  const bay=doors(parts)
  assert.equal(bay.filter(p=>p.role==="loading_bay_frame").length,1)
  assert.equal(bay.filter(p=>p.role==="loading_bay_panel").length,1)
  assert.ok(bay.filter(p=>p.role==="loading_bay_slat").length>=10)
  assert.equal(bay.filter(p=>p.role==="loading_bay_status").length,1)
  assert.equal(JSON.stringify(boxes),before)
  for(const p of bay){
    assert.equal(p.facility_id,depot)
    assert.ok(p.x+p.width_m/2<50)
    assert.ok(p.x-p.width_m/2>=49.87-1e-9)
    assert.ok(p.z-p.depth_m/2>=-60 && p.z+p.depth_m/2<=-20)
    assert.ok(p.base_m>=0 && p.base_m+p.height_m<24)
  }
  assert.equal(surfaceCameraSegmentClear(boxes,45,-40,60,-40),false)
})

test("shutter is not generated for partial or unrelated wall geometry",()=>{
  assert.deepEqual(doors(facadePlan([back,roof,wall]).parts),[])
  assert.deepEqual(doors(facadePlan([front]).parts),[])
  assert.deepEqual(doors(facadePlan([{...front,depth_m:20},roof]).parts),[])
})
