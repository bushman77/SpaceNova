// Generic static EQG scene adapter. Does not generate terrain or admit players.
import * as THREE from "three"
import {readStaticEqg} from "./eqg_archive.mjs"

export function createEqgGeometry(decoded){
  const geometry=new THREE.BufferGeometry()
  geometry.setAttribute("position",new THREE.BufferAttribute(decoded.positions,3))
  geometry.setAttribute("normal",new THREE.BufferAttribute(decoded.normals,3))
  geometry.setAttribute("uv",new THREE.BufferAttribute(decoded.uvs,2))
  geometry.setIndex(new THREE.BufferAttribute(decoded.indices,1))
  for(const group of decoded.groups)geometry.addGroup(group.start,group.count,group.materialIndex)
  geometry.computeBoundingBox()
  geometry.computeBoundingSphere()
  return geometry
}

async function loadPng(bytes){
  const url=URL.createObjectURL(new Blob([bytes],{type:"image/png"}))
  try{return await new THREE.TextureLoader().loadAsync(url)}
  finally{URL.revokeObjectURL(url)}
}

export async function createEqgScene(decoded,{loadTexture=loadPng,onProgress=()=>{}}={}){
  const textures=new Map(),materials=[]
  let geometry,mesh,disposed=false
  const group=new THREE.Group()
  group.name="eqg:"+decoded.zone
  function dispose(){
    if(disposed)return
    disposed=true
    group.removeFromParent()
    if(mesh)group.remove(mesh)
    geometry?.dispose()
    for(const material of materials)material.dispose()
    for(const texture of new Set(textures.values()))texture.dispose()
    textures.clear()
  }
  try{
    // Load once per unique archive texture, not once per material.
    for(const [name,bytes] of decoded.textures){
      const texture=await loadTexture(bytes)
      if(!texture?.isTexture)throw Error("EQG: texture decode failed: "+name)
      textures.set(name,texture)
      texture.colorSpace=THREE.SRGBColorSpace
      texture.wrapS=texture.wrapT=THREE.RepeatWrapping
      // AI3D normalizes source UVs to flipped PNG upload convention.
      texture.flipY=true
      texture.anisotropy=4
      texture.needsUpdate=true
      onProgress(textures.size,decoded.textures.size)
    }
    for(const m of decoded.materials){
      const map=textures.get(m.texture)
      if(!map)throw Error("EQG: missing material texture: "+m.texture)
      const alpha=m.shader==="Alpha_MaxC1.fx",cutout=m.shader==="Chroma_MaxC1.fx"
      const material=new THREE.MeshStandardMaterial({
        name:m.name,map,color:0xffffff,roughness:0.85,metalness:0,
        side:THREE.FrontSide,transparent:alpha,alphaTest:cutout?0.5:0,
        depthWrite:!alpha,
      })
      materials.push(material)
    }
    // The compiler already emits both windings for double-sided surfaces.
    geometry=createEqgGeometry(decoded)
    mesh=new THREE.Mesh(geometry,materials)
    mesh.name=decoded.zone
    group.add(mesh)
    return {group,mesh,bounds:geometry.boundingBox.clone(),stats:{vertices:decoded.vertexCount,triangles:decoded.triangleCount,materials:materials.length,textures:textures.size},dispose}
  }catch(error){dispose();throw error}
}
export async function loadEqgScene(bytes,zone,options={}){
  return createEqgScene(await readStaticEqg(bytes,zone,options.decoder),options)
}
