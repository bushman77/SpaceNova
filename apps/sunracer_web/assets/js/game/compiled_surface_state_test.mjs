import test from "node:test"
import assert from "node:assert/strict"
import {compiledSurfaceId,compiledSurfaceReady,retainCompiledSurface} from "./compiled_surface_state.mjs"
import {terrainCompatible} from "./earth_terrain.mjs"
test("compiled walking gate requires the exact loaded archive and resets on release",()=>{
  const id="eqg:"+"a".repeat(64),pose={room_id:"earth_surface",terrain_data_id:id}
  assert.equal(compiledSurfaceId(pose),id)
  assert.equal(terrainCompatible(pose),false)
  const release=retainCompiledSurface(id),release2=retainCompiledSurface(id)
  assert.equal(terrainCompatible(pose),true)
  assert.equal(terrainCompatible({...pose,terrain_data_id:"eqg:"+"b".repeat(64)}),false)
  release();release()
  assert.equal(compiledSurfaceReady(id),true)
  release2()
  assert.equal(terrainCompatible(pose),false)
  assert.equal(compiledSurfaceId({...pose,room_id:"main_hangar"}),null)
})
