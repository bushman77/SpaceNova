import test from "node:test"
import assert from "node:assert/strict"
import {SIDE,TILE_BYTES,EARTH_RADIUS_M,decodeTerrainTile,tileHeight,tileVertexDirection,
  terrainFrame,sphericalTileData,nearbyTerrainKeys,TerrainTileCache} from "./planetary_terrain.mjs"

function record(key, fn=()=>0) {
  const bytes=Buffer.alloc(TILE_BYTES)
  for(let j=0;j<SIDE;j++)for(let i=0;i<SIDE;i++)bytes.writeInt32LE(fn(i,j),(j*SIDE+i)*4)
  return {key,samples:bytes.toString("base64")}
}
const tile=(key,fn)=>decodeTerrainTile(record(key,fn))
const vertex=(mesh,i,j)=>Array.from(mesh.positions.slice((j*SIDE+i)*3,(j*SIDE+i)*3+3))

test("signed little-endian heights and both triangles match Core fixtures",()=>{
  const t=tile(["px",0,0,0],(i,j)=>i*10+j*20-100)
  for(const [u,v] of [[0,0],[.1,.2],[.99,.99],[1,1]])
    assert.ok(Math.abs(tileHeight(t,u,v)-(32*u+64*v-10))<1e-9)
  assert.throws(()=>tile(["px",0,0,0],()=>-2147483648),/unavailable/)
  assert.throws(()=>decodeTerrainTile({key:["px",0,0,0],samples:"AAAA"}),/payload/)
  assert.throws(()=>tile(["px",0,1,0]),/payload/)
})

test("same-level neighboring tiles and different cube faces share vertices",()=>{
  const frame=terrainFrame(0,45)
  const a=sphericalTileData(tile(["px",1,0,0]),frame)
  const b=sphericalTileData(tile(["px",1,1,0]),frame)
  for(let j=0;j<SIDE;j++)assert.deepEqual(vertex(a,32,j),vertex(b,0,j))
  const px=sphericalTileData(tile(["px",0,0,0]),frame)
  const py=sphericalTileData(tile(["py",0,0,0]),frame)
  for(let j=0;j<SIDE;j++)assert.deepEqual(vertex(px,32,j),vertex(py,0,j))
})

test("camera-relative coordinates and outward winding on all six faces",()=>{
  const frames={px:[0,0],nx:[0,180],py:[0,90],ny:[0,-90],pz:[90,0],nz:[-90,0]}
  for(const [face,[lat,lon]] of Object.entries(frames)){
    const mesh=sphericalTileData(tile([face,0,0,0],()=>123),terrainFrame(lat,lon,12.3))
    assert.equal(mesh.positions.length,1089*3)
    assert.equal(mesh.indices.length,6144)
    assert.ok(Math.hypot(...vertex(mesh,16,16))<1e-6)
    const [a,b,c]=mesh.indices
    const p=n=>Array.from(mesh.positions.slice(n*3,n*3+3))
    const u=p(b).map((x,i)=>x-p(a)[i]),v=p(c).map((x,i)=>x-p(a)[i])
    const cross=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
    assert.ok(cross.reduce((s,x,i)=>s+x*mesh.normals[a*3+i],0)>0)
  }
  const [x,y,z]=tileVertexDirection(["px",0,0,0],16,16)
  assert.deepEqual([x,y,z],[1,0,0])
  assert.equal(EARTH_RADIUS_M,6371000)
})

test("radius query crosses cube seams and refuses excess tile budgets",()=>{
  const keys=nearbyTerrainKeys(0,45,2500,5)
  assert.ok(keys.some(k=>k[0]==="px"))
  assert.ok(keys.some(k=>k[0]==="py"))
  assert.equal(new Set(keys.map(k=>k.join(":"))).size,keys.length)
  assert.throws(()=>nearbyTerrainKeys(0,45,1000000,5,1),/budget/)
})

test("cache validates entire batches, evicts least recently used and isolates revisions",()=>{
  const cache=new TerrainTileCache(2)
  const a=["px",0,0,0],b=["nx",0,0,0],c=["py",0,0,0]
  cache.setRevision("v1")
  cache.accept({revision:"v1",tiles:[record(a),record(b)]})
  assert.ok(cache.get(a))
  cache.accept({revision:"v1",tiles:[record(c)]})
  assert.equal(cache.size,2)
  assert.equal(cache.get(b),undefined)
  assert.throws(()=>cache.accept({revision:"v1",tiles:[record(b),{key:c,samples:"bad"}]}))
  assert.equal(cache.get(b),undefined)
  assert.throws(()=>cache.accept({revision:"old",tiles:[record(b)]}),/stale/)
  cache.setRevision("v2")
  assert.equal(cache.size,0)
})
