import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {createEqgScene} from "./eqg_scene.mjs"
function fixture(){
  return {zone:"fixture",positions:new Float32Array([0,0,0,2,0,0,0,0,2]),normals:new Float32Array([0,1,0,0,1,0,0,1,0]),uvs:new Float32Array([0,0,1,0,0,1]),indices:new Uint32Array([0,2,1,0,2,1,0,2,1]),groups:[0,1,2].map(i=>({start:3*i,count:3,materialIndex:i})),materials:["Opaque_MaxCB1.fx","Chroma_MaxC1.fx","Alpha_MaxC1.fx"].map((shader,i)=>({name:"mat"+i,shader,texture:"tex_0000.png"})),textures:new Map([["tex_0000.png",new Uint8Array([1])]]),vertexCount:3,triangleCount:3}
}
test("static EQG scene retains geometry and material groups with shared texture",async()=>{
  let loads=0,disposed=0
  const texture=new THREE.Texture()
  texture.addEventListener("dispose",()=>disposed++)
  const result=await createEqgScene(fixture(),{loadTexture:async()=>{loads++;return texture}})
  assert.equal(loads,1)
  assert.equal(result.mesh.geometry.groups.length,3)
  assert.deepEqual(result.bounds.max.toArray(),[2,0,2])
  const [opaque,cutout,alpha]=result.mesh.material
  assert.equal(opaque.transparent,false);assert.equal(cutout.alphaTest,.5)
  assert.equal(alpha.transparent,true);assert.equal(alpha.depthWrite,false)
  assert.equal(opaque.map,alpha.map);assert.equal(opaque.side,THREE.FrontSide)
  assert.equal(texture.wrapS,THREE.RepeatWrapping);assert.equal(texture.flipY,true)
  assert.equal(texture.colorSpace,THREE.SRGBColorSpace)
  const scene=new THREE.Scene();scene.add(result.group)
  result.dispose();result.dispose()
  assert.equal(scene.children.length,0);assert.equal(disposed,1)
})
test("partially loaded textures disposed on failure",async()=>{
  const data=fixture(),texture=new THREE.Texture();let disposed=0,calls=0
  texture.addEventListener("dispose",()=>disposed++)
  data.textures.set("tex_0001.png",new Uint8Array([2]))
  await assert.rejects(createEqgScene(data,{loadTexture:async()=>{if(calls++)throw Error("decode failure");return texture}}),/decode failure/)
  assert.equal(disposed,1)
})
