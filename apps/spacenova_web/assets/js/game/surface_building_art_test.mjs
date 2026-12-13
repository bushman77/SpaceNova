import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {buildingFloorPlan} from "./surface_building_art.mjs"
import {COMMISSIONED_BOXES} from "./surface_layout_fixture.mjs"
import {buildEarthSurface} from "./earth_surface_art.mjs"
import {SURFACE_FALLBACK} from "./earth_architecture_materials.mjs"

test("all three floors fit commissioned footprints at the foundation", () => {
  const floors = buildingFloorPlan(COMMISSIONED_BOXES)
  assert.equal(floors.length,3)
  for (const floor of floors) {
    const roof = COMMISSIONED_BOXES.find(b => b.facility_id === floor.facility_id && b.kind === "roof")
    for (const key of ["x","z","width_m","depth_m"]) assert.equal(floor[key],roof[key])
    assert.equal(floor.base_m,0)
    assert.equal(floor.height_m,.06)
  }
  assert.deepEqual(buildingFloorPlan([]),[])
  assert.deepEqual(buildingFloorPlan(COMMISSIONED_BOXES.filter(b => b.kind === "roof")),[])
})

test("shared corrugated cladding, concrete floors and exactly three panels are mounted in both rendering modes", () => {
  for (const lowPower of [false,true]) {
    const interior = {THREE,scene:new THREE.Scene(),materials:[],geometries:[],
      textures:[],lights:[],signTexts:[],lowPower,architecturePack:null}
    buildEarthSurface(interior)
    interior.setSurfaceStructures(COMMISSIONED_BOXES)
    const group = interior.node.children.find(c => c.isGroup)
    const shells = group.children.filter(c => ["wall","roof"].includes(c.userData.structureKind))
    const floors = group.children.filter(c => c.userData.structureKind === "floor")
    assert.equal(shells.length,COMMISSIONED_BOXES.filter(b => ["wall","roof"].includes(b.kind)).length)
    assert.equal(new Set(shells.map(m => m.material)).size,1)
    assert.equal(shells[0].material.color.getHex(),SURFACE_FALLBACK.corrugated_iron.color)
    for (const shell of shells) {
      assert.ok(Math.max(...shell.geometry.getAttribute("uv").array)>1)
    }
    assert.equal(floors.length,3)
    assert.equal(new Set(floors.map(m => m.material)).size,1)
    assert.equal(floors[0].material.color.getHex(),SURFACE_FALLBACK.concrete.color)
    assert.equal(group.children.filter(c => c.userData.utilityPanel).length,3)
    let count = 0
    const instances = interior.node.children.filter(c => c.isInstancedMesh)
    assert.ok(instances.length>0)
    for (const mesh of instances) mesh.addEventListener("dispose",()=>count++)
    interior.disposeSurface()
    assert.equal(count,instances.length)
  }
})
