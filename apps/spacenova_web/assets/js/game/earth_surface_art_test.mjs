import {createHash} from "node:crypto"
import {readFileSync} from "node:fs"
import {DEM_BASE64, DEM_SHA256, DEM_DATUM_M, DEM_ATTRIBUTION} from "./earth_dem_data.mjs"
import test from "node:test"
import assert from "node:assert/strict"
import {surfaceTiles, terrainTileData, terrainTrees, TILE_M, SURFACE_HALF_M, SURFACE_ID} from "./earth_surface_art.mjs"
import {terrainHeight, proceduralVertex, sampleDem, terrainCompatible, TERRAIN_DATA_ID, GRID_STEP, terrainSample, terrainCovered} from "./earth_terrain.mjs"
import {stationLayout} from "./forward_refinery_art.mjs"

test("Earth surface has a bounded local terrain pool and a separate scene", () => {
  assert.equal(stationLayout(SURFACE_ID), "surface")
  assert.equal(stationLayout("sol:base:earth"), "refinery")
  assert.equal(surfaceTiles(0,0).length,49)
  const before = surfaceTiles(0,0)
  const after = surfaceTiles(TILE_M,0)
  assert.notDeepEqual(before,after)
  for (const [x,z] of [[0,0],[8000,8000],[-8000,-8000]]) {
    const tiles = surfaceTiles(x,z)
    assert.ok(tiles.length <= 49)
    assert.equal(new Set(tiles.map(t => t.i+":"+t.j)).size, tiles.length)
    assert.ok(tiles.every(t => Math.abs(t.x)+TILE_M/2 <= SURFACE_HALF_M &&
      Math.abs(t.z)+TILE_M/2 <= SURFACE_HALF_M))
  }
  assert.deepEqual(surfaceTiles(NaN,0),[])
})

test("triangle height matches shared Core fixtures", () => {
  for (const [x,z,h] of [
    [0,0,0],[42,-42,0],[251.5,-377.2,48.650436399357865],
    [0,-930,259.9132646676189],[499.9,-950.2,183.1343757291532],
    [-125.7,-831.4,263.9729213398179],[7999,7999,41.21494583637462],
  ]) assert.ok(Math.abs(terrainHeight(x,z,proceduralVertex)-h)<1e-6)
})

test("adjacent tiles share exact edge elevations, colors and normals", () => {
  const tiles=surfaceTiles(0,0)
  const a=tiles.find(t=>t.i===16&&t.j===15)
  const b=tiles.find(t=>t.i===17&&t.j===15)
  const left=terrainTileData(a),right=terrainTileData(b)
  const n=TILE_M/GRID_STEP,side=n+1
  assert.equal(left.positions.length,side*side*3)
  assert.equal(left.indices.length,n*n*6)
  assert.deepEqual(Array.from(left.indices.slice(0,6)),[0,side,1,1,side,side+1])
  for(let j=0;j<=n;j++){
    const i=(j*side+n)*3,k=j*side*3
    assert.equal(left.positions[i+1],right.positions[k+1])
    assert.deepEqual(left.normals.slice(i,i+3),right.normals.slice(k,k+3))
    assert.deepEqual(left.colors.slice(i,i+3),right.colors.slice(k,k+3))
  }
  // Compare the triangle interpolator with actual mesh vertex interpolation.
  const k=0, x=a.x-TILE_M/2+2, z=a.z-TILE_M/2+3
  const expected=.5*left.positions[k+1]+.2*left.positions[4]+.3*left.positions[side*3+1]
  assert.ok(Math.abs(terrainHeight(x,z)-expected)<1e-4)
})

test("vegetation is deterministic, bounded and clear of the arrival pad", () => {
  for(const tile of surfaceTiles(0,0)){
    const trees=terrainTrees(tile)
    assert.deepEqual(trees,terrainTrees(tile))
    assert.ok(trees.length<=400)
    for(const tree of trees){
      assert.ok(Math.max(Math.abs(tree.x),Math.abs(tree.z))>=120)
      assert.ok(Math.abs(tree.x-tile.x)<TILE_M/2 && Math.abs(tree.z-tile.z)<TILE_M/2)
      assert.equal(tree.h,terrainHeight(tree.x,tree.z))
    }
  }
})

test("signed DEM grid uses the same interpolation and bounds as Core", () => {
  const view = new DataView(new ArrayBuffer(323*323*2))
  for(let j=0;j<323;j++) for(let i=0;i<323;i++)
    view.setInt16((j*323+i)*2,i+2*j-483,true)
  for (const [x,z,h] of [[0,0,0],[20,-15,-.02],[-9000,-9000,-48.3],[9000,9000,48.3]])
    assert.ok(Math.abs(sampleDem(view,x,z)-h)<1e-9)
  assert.equal(terrainHeight(70,70),0)
  assert.equal(terrainCompatible({room_id:"main_hangar"}),true)
  assert.equal(terrainCompatible({room_id:"earth_surface",terrain_data_id:TERRAIN_DATA_ID}),true)
  assert.equal(terrainCompatible({room_id:"earth_surface",terrain_data_id:"other-data"}),false)
})

test("generated client and Core payloads have byte-identical data and fingerprint", () => {
  const server=readFileSync(new URL("../../../../core/priv/terrain/earth_arrival.b64",import.meta.url),"utf8").trim()
  if(DEM_BASE64===null) {
    assert.equal(server,"none")
    assert.equal(DEM_SHA256,null)
  } else {
    assert.equal(server,DEM_BASE64)
    const data=Buffer.from(DEM_BASE64,"base64")
    assert.equal(data.byteLength,323*323*2)
    assert.equal(createHash("sha256").update(data).digest("hex"),DEM_SHA256)
    assert.ok(Number.isFinite(DEM_DATUM_M))
    assert.match(DEM_ATTRIBUTION,/Copernicus WorldDEM-30/)
  }
})

test("authoritative coverage contract distinguishes missing terrain from height", () => {
  for (const [x,z] of [[0,0],[SURFACE_HALF_M,SURFACE_HALF_M],[-SURFACE_HALF_M,-SURFACE_HALF_M]]) {
    assert.equal(terrainCovered(x,z),true)
    assert.equal(terrainSample(x,z),terrainHeight(x,z))
  }
  for (const [x,z] of [[SURFACE_HALF_M+0.1,0],[0,-SURFACE_HALF_M-0.1],[NaN,0],[null,0]]) {
    assert.equal(terrainCovered(x,z),false)
    assert.equal(terrainSample(x,z),null)
  }
})
