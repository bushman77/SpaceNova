import test from "node:test"
import assert from "node:assert/strict"
import {SURFACE_VIEW_OPTIONS, surfaceViewSpec, readSurfaceView, saveSurfaceView, applyViewFar, SPACE_FAR} from "./surface_view_distance.mjs"
import {surfaceTiles, TILE_M, SURFACE_HALF_M} from "./earth_surface_art.mjs"

test("surface presets coordinate fog, camera clipping and bounded tile coverage",()=>{
  for(const [index,spec] of SURFACE_VIEW_OPTIONS.entries()){
    const tiles=surfaceTiles(0,0,spec.ring)
    assert.equal(tiles.length,[49,121,289][index])
    assert.ok(spec.fogNear<spec.fogFar && spec.fogFar<spec.far)
    assert.ok(spec.far<=spec.ring*TILE_M)
    const edge=surfaceTiles(SURFACE_HALF_M,SURFACE_HALF_M,spec.ring)
    assert.ok(edge.every(t=>Math.abs(t.x)+TILE_M/2<=SURFACE_HALF_M &&
      Math.abs(t.z)+TILE_M/2<=SURFACE_HALF_M))
  }
  assert.deepEqual(surfaceTiles(0,0,100),[])
})

test("preferences default to medium, low-power stays short and invalid values are safe",()=>{
  assert.equal(surfaceViewSpec(null).id,"medium")
  assert.equal(surfaceViewSpec("long",true).id,"short")
  assert.equal(surfaceViewSpec("invalid").id,"medium")
  const values=new Map()
  const storage={getItem:k=>values.get(k),setItem:(k,v)=>values.set(k,v)}
  assert.equal(readSurfaceView(storage),"medium")
  assert.equal(saveSurfaceView(storage,"long"),"long")
  assert.equal(readSurfaceView(storage),"long")
  assert.equal(readSurfaceView({getItem(){throw Error("blocked")}}),"medium")
})

test("surface clipping restores the original orbital camera and avoids redundant projection updates",()=>{
  let updates=0
  const camera={far:SPACE_FAR,near:.1,updateProjectionMatrix(){updates++}}
  applyViewFar(camera,surfaceViewSpec("long"))
  assert.equal(camera.far,4000)
  applyViewFar(camera,surfaceViewSpec("long"))
  assert.equal(updates,1)
  applyViewFar(camera)
  assert.equal(camera.far,3000)
  assert.equal(camera.near,.1)
  assert.equal(updates,2)
})
