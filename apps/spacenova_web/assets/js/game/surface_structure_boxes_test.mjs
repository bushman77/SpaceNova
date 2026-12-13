import test from "node:test"
import assert from "node:assert/strict"
import {surfaceStructureBoxes, surfaceCameraSegmentClear} from "./surface_structure_boxes.mjs"
import {projectSbsRelayWorld} from "./sbs_relay_world.mjs"

const wall = {kind:"wall",x:-50,z:5,base_m:0,width_m:.4,depth_m:10,height_m:6}

test("only bounded public geometry survives both client and LAN projection", () => {
  const boxes = [{...wall, secret:"private", nested:{token:"hidden"}}]
  assert.deepEqual(surfaceStructureBoxes(boxes),[wall])
  const map = {map_id:"sol:free_earth",tick:1,entities:[],surface_structure_boxes:boxes}
  assert.deepEqual(projectSbsRelayWorld(map).surface_structure_boxes,[wall])
})

test("malformed geometry and excess box count reject the whole layout", () => {
  for (const input of [null,[{...wall,width_m:0}],[{...wall,x:NaN}],
    [{...wall,kind:"unknown"}],Array.from({length:65},()=>wall)]) {
    assert.deepEqual(surfaceStructureBoxes(input),[])
  }
})

test("camera smoothing cannot cut across a solid wall or its clearance", () => {
  assert.equal(surfaceCameraSegmentClear([wall],-45,5,-60,5),false)
  assert.equal(surfaceCameraSegmentClear([wall],-45,-3,-60,-3),true)
  assert.equal(surfaceCameraSegmentClear([wall],-48,5,-60,5),false)
  assert.equal(surfaceCameraSegmentClear([{...wall,kind:"roof"}],-45,5,-60,5),true)
})

test("facility identity survives the bounded local relay without private fields", () => {
  const facility_id = "sol:surface:earth:continental_gateway:freight_office"
  const box = {...wall,facility_id}
  const map = {map_id:"sol:free_earth",tick:1,entities:[],surface_structure_boxes:[{...box,secret:"hidden"}]}
  assert.deepEqual(projectSbsRelayWorld(map).surface_structure_boxes,[box])
  assert.deepEqual(surfaceStructureBoxes([{...wall,facility_id:"invalid"}]),[wall])
})

test("solid office furnishings survive the relay and block camera interpolation", () => {
  const facility_id="sol:surface:earth:continental_gateway:freight_office"
  for (const kind of ["counter","workstation"]) {
    const b={kind,facility_id,x:61.5,z:27.5,base_m:0,width_m:3,depth_m:7,height_m:4.5}
    const map={map_id:"sol:free_earth",tick:1,entities:[],surface_structure_boxes:[b]}
    assert.deepEqual(projectSbsRelayWorld(map).surface_structure_boxes,[b])
    assert.equal(surfaceCameraSegmentClear([b],55,28,66,28),false)
    assert.equal(surfaceCameraSegmentClear([b],55,35,66,35),true)
  }
})
