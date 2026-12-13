import test from "node:test"
import assert from "node:assert/strict"
import {compileCollision} from "./eqg_collision.mjs"
test("indexes only solid triangles and preserves archive identity",()=>{
  const mesh={positions:new Float32Array([0,0,0,64,0,0,0,4,64,0,9,0,1,9,0,0,9,1]),indices:new Uint32Array([0,1,2,3,4,5]),triangleFlags:new Uint32Array([65536,65537])}
  const result=compileCollision(mesh,"ab".repeat(32)),v=new DataView(result.bytes.buffer)
  assert.equal(result.solidTriangles,1);assert.equal(result.cellReferences,4)
  assert.equal(v.getUint32(16,true),2);assert.equal(v.getUint32(20,true),2)
  assert.equal(result.bytes[28],0xab);assert.equal(v.getUint32(76,true),4)
  assert.equal(v.getFloat32(60+20+4*7,true),4)
})
test("rejects invalid hash, no solids and excessive coordinates",()=>{
  const mesh={positions:new Float32Array([0,0,0,1,0,0,0,0,1]),indices:new Uint32Array([0,1,2]),triangleFlags:new Uint32Array([65537])}
  assert.throws(()=>compileCollision(mesh,"bad"),/hash/)
  assert.throws(()=>compileCollision(mesh,"00".repeat(32)),/grid/)
  mesh.triangleFlags[0]=65536;mesh.positions[0]=1e9
  assert.throws(()=>compileCollision(mesh,"00".repeat(32)),/coordinate/)
})
