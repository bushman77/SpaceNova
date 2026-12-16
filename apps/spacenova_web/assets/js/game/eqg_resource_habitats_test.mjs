import test from "node:test"
import assert from "node:assert/strict"
import {buildGatewayHabitats} from "./eqg_resource_habitats.mjs"
import {GATEWAY_TREE_SHA} from "./eqg_tree_collision.mjs"
function fixture(){
  const positions=[100,0,100,120,0,100,100,0,120,200,0,200,220,12,200,200,0,220]
  const indices=[0,1,2,3,4,5],flags=[65536,65536]
  for(const angle of [0,Math.PI/2]){
    const v=positions.length/3,dx=Math.cos(angle)*8.1,dz=Math.sin(angle)*8.1
    const quad=[300-dx,-.6,300-dz,300+dx,-.6,300+dz,300-dx,15.6,300-dz,300+dx,15.6,300+dz]
    positions.push(...quad,...quad)
    indices.push(v,v+1,v+2,v+1,v+3,v+2,v+4,v+6,v+5,v+5,v+6,v+7)
    flags.push(65537,65537,65537,65537)
  }
  return {positions:new Float32Array(positions),indices:new Uint32Array(indices),triangleFlags:new Uint32Array(flags),
    groups:[{start:0,count:3,materialIndex:0},{start:3,count:3,materialIndex:1},{start:6,count:24,materialIndex:2}],
    materials:[{shader:"Opaque_MaxCB1.fx"},{shader:"Opaque_MaxCB1.fx"},{shader:"Chroma_MaxC1.fx"}]}
}
test("stable plant, rock and branch sites follow authored habitats",()=>{
  const mesh=fixture(),result=buildGatewayHabitats(mesh,GATEWAY_TREE_SHA)
  assert.deepEqual(result,buildGatewayHabitats(mesh,GATEWAY_TREE_SHA))
  assert.equal(result.nodes.length,3)
  const plant=result.nodes.find(n=>n.item==="plant_fibre"),rock=result.nodes.find(n=>n.item==="granite"),branch=result.nodes.find(n=>n.item==="branch")
  assert.equal(plant.x,106.67);assert.equal(rock.x,206.67)
  assert.ok(Math.abs(Math.hypot(branch.x-300,branch.z-300)-2.5)<.02)
  assert.throws(()=>buildGatewayHabitats(mesh,"00".repeat(32)),/known Gateway/)
})
