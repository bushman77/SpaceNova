import test from "node:test"
import assert from "node:assert/strict"
import {withGatewayTreeCollision,GATEWAY_TREE_SHA,detectCrossedTrees} from "./eqg_tree_collision.mjs"
import {createLocalCollision} from "./compiled_local_collision.mjs"
import {compileCollision} from "./eqg_collision.mjs"
function fixture(){
  // Flat ground and a crossed pair of AI3D-sized cutout planes.
  const positions=[-20,0,-20,20,0,-20,-20,0,20,20,0,20]
  const indices=[0,1,2,1,3,2],flags=[65536,65536]
  for(const angle of [0,Math.PI/2]){
    const v=positions.length/3,dx=Math.cos(angle)*8.1,dz=Math.sin(angle)*8.1
    const quad=[-dx,-.6,-dz,dx,-.6,dz,-dx,15.6,-dz,dx,15.6,dz]
    positions.push(...quad,...quad)
    indices.push(v,v+1,v+2,v+1,v+3,v+2,v+4,v+6,v+5,v+5,v+6,v+7)
    flags.push(65537,65537,65537,65537)
  }
  return {positions:new Float32Array(positions),indices:new Uint32Array(indices),triangleFlags:new Uint32Array(flags),
    groups:[{start:0,count:6,materialIndex:0},{start:6,count:24,materialIndex:1}],
    materials:[{shader:"Opaque_MaxCB1.fx"},{shader:"Chroma_MaxC1.fx"}]}
}
test("crossed billboards get one solid trunk, not canopy collision",()=>{
  const original=fixture(),result=withGatewayTreeCollision(original,GATEWAY_TREE_SHA)
  assert.equal(result.treeCount,1)
  assert.equal(result.mesh.triangleFlags.length,original.triangleFlags.length+16)
  const world=createLocalCollision(result.mesh)
  assert.equal(world.ground(0,0),0)
  assert.equal(world.step(-.9,0,-.6,0),null)
  assert.equal(world.step(-.9,2,-.6,2),0)
  assert.equal(world.step(4,0,4.15,0),0)
  assert.equal(compileCollision(result.mesh,GATEWAY_TREE_SHA).solidTriangles,18)
  assert.equal(withGatewayTreeCollision(original,"00".repeat(32)).mesh,original)
})
test("one cutout plane or mismatched pair is not treated as a tree",()=>{
  const mesh=fixture()
  mesh.groups[1].count=12
  assert.deepEqual(detectCrossedTrees(mesh),[])
  assert.throws(()=>withGatewayTreeCollision(mesh,GATEWAY_TREE_SHA),/did not match/)
})
