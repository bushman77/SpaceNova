import * as THREE from "three"
import {CUTTER_EYE_HEIGHT,viewDirection} from "./surface_cutter.mjs"
import {visualHash,rockSample,mineralTile,sparkSample,fragmentSample} from "./surface_mining_art.mjs"

const UP=new THREE.Vector3(0,1,0)
const Z=new THREE.Vector3(0,0,1)
const clamp=n=>Math.max(0,Math.min(1,n))
const texture=(bytes,size,srgb=false)=>{
  const result=new THREE.DataTexture(bytes,size,size,THREE.RGBAFormat)
  result.wrapS=result.wrapT=THREE.RepeatWrapping
  result.magFilter=THREE.LinearFilter
  result.minFilter=THREE.LinearMipmapLinearFilter
  result.generateMipmaps=true
  if(srgb)result.colorSpace=THREE.SRGBColorSpace
  result.needsUpdate=true
  return result
}

// Two shared mineral texture maps and a tiny soft particle texture per
// loaded surface. Materials are owned by each marker, not by the textures.
export function createMiningArt(){
  const size=256,{color,bump}=mineralTile(size)
  const albedo=texture(color,size,true),relief=texture(bump,size)
  albedo.repeat.set(3,2);relief.repeat.set(3,2)
  const glowSize=32,bytes=new Uint8Array(glowSize*glowSize*4)
  for(let y=0;y<glowSize;y++)for(let x=0;x<glowSize;x++){
    const r=Math.hypot((x+.5)/glowSize*2-1,(y+.5)/glowSize*2-1)
    const i=(y*glowSize+x)*4
    bytes[i]=bytes[i+1]=bytes[i+2]=255
    bytes[i+3]=Math.round(Math.pow(Math.max(0,1-r),2.2)*255)
  }
  const glow=texture(bytes,glowSize)
  glow.wrapS=glow.wrapT=THREE.ClampToEdgeWrapping
  return {albedo,relief,glow,dispose(){albedo.dispose();relief.dispose();glow.dispose()}}
}

export function createMineralMesh(node,art){
  const iron=node.item_id==="iron_ore",seed=visualHash(node.id)
  const geo=new THREE.IcosahedronGeometry(1,7)
  const pos=geo.getAttribute("position"),colors=new Float32Array(pos.count*3)
  const cache=new Map(),keys=[]
  for(let i=0;i<pos.count;i++){
    const x=pos.getX(i),y=pos.getY(i),z=pos.getZ(i)
    // Icosahedron faces duplicate vertices. Reuse the deterministic spatial
    // sample to avoid recalculating mineral noise for every triangle corner.
    const key=[x,y,z].map(n=>Math.round(n*1000000)).join(",")
    keys.push(key)
    let sample=cache.get(key)
    if(!sample){sample=rockSample(x,y,z,seed,iron);cache.set(key,sample)}
    pos.setXYZ(i,...sample.point)
    colors.set(sample.color,i*3)
  }
  geo.setAttribute("color",new THREE.BufferAttribute(colors,3))
  geo.computeVertexNormals()
  // Keep weathered facets but share part of their normals across coincident
  // vertices. The result reads as rock, not as a flat-shaded polyhedron.
  const normals=geo.getAttribute("normal"),averages=new Map()
  const v=new THREE.Vector3()
  for(let i=0;i<pos.count;i++){
    const key=keys[i]
    if(!averages.has(key))averages.set(key,new THREE.Vector3())
    averages.get(key).add(v.fromBufferAttribute(normals,i))
  }
  for(const normal of averages.values())normal.normalize()
  for(let i=0;i<pos.count;i++){
    v.fromBufferAttribute(normals,i).lerp(averages.get(keys[i]),.70).normalize()
    normals.setXYZ(i,v.x,v.y,v.z)
  }
  geo.computeBoundingSphere()
  const mat=new THREE.MeshStandardMaterial({vertexColors:true,map:art.albedo,bumpMap:art.relief,
    bumpScale:iron ? .054 : .043,roughness:iron ? .86 : .93,metalness:iron ? .12 : .015})
  const mesh=new THREE.Mesh(geo,mat)
  mesh.name=iron?"iron-ore-outcrop":"granite-outcrop"
  mesh.position.y=.57
  return mesh
}

// The visual ray terminates on the actual mesh rather than inside the
// server's aim sphere. This raycast never participates in mining validation.
export function mineralImpact(parent,marker,pose,hit){
  if(!marker?.userData?.mineralMesh)return hit
  const mesh=marker.userData.mineralMesh
  parent.updateWorldMatrix(true,false)
  marker.updateWorldMatrix(false,true)
  const eye=parent.localToWorld(new THREE.Vector3(pose.x,pose.y+CUTTER_EYE_HEIGHT,pose.z))
  const d=viewDirection(pose)
  const dir=new THREE.Vector3(d.x,d.y,d.z).transformDirection(parent.matrixWorld)
  const raycaster=new THREE.Raycaster(eye,dir,0,8)
  const result=raycaster.intersectObject(mesh,false)[0]
  if(!result)return hit
  const point=parent.worldToLocal(result.point.clone())
  const normal=(result.normal??result.face?.normal)?.clone()
  if(normal){
    normal.applyMatrix3(new THREE.Matrix3().getNormalMatrix(mesh.matrixWorld))
    normal.transformDirection(new THREE.Matrix4().copy(parent.matrixWorld).invert())
    point.addScaledVector(normal,.012)
  }
  return {x:point.x,y:point.y,z:point.z,normal}
}

export function createMiningBeam(art){
  const group=new THREE.Group()
  const ray=new THREE.Mesh(new THREE.CylinderGeometry(.009,.009,1,8),
    new THREE.MeshBasicMaterial({color:0xfff2bd}))
  const glow=new THREE.Mesh(new THREE.CylinderGeometry(.027,.027,1,8),
    new THREE.MeshBasicMaterial({color:0xff7720,transparent:true,opacity:.36,depthWrite:false,blending:THREE.AdditiveBlending}))
  const impact=new THREE.Sprite(new THREE.SpriteMaterial({map:art.glow,color:0xffad38,
    transparent:true,depthWrite:false,blending:THREE.AdditiveBlending}))
  const hotSpot=new THREE.Sprite(new THREE.SpriteMaterial({map:art.glow,color:0xfff5cf,
    transparent:true,depthWrite:false,blending:THREE.AdditiveBlending}))
  const sparkGeometry=new THREE.BufferGeometry()
  const sparkPositions=new Float32Array(28*2*3),sparkColors=new Float32Array(sparkPositions.length)
  sparkGeometry.setAttribute("position",new THREE.BufferAttribute(sparkPositions,3).setUsage(THREE.DynamicDrawUsage))
  sparkGeometry.setAttribute("color",new THREE.BufferAttribute(sparkColors,3).setUsage(THREE.DynamicDrawUsage))
  const sparks=new THREE.LineSegments(sparkGeometry,new THREE.LineBasicMaterial({
    vertexColors:true,transparent:true,depthWrite:false,blending:THREE.AdditiveBlending}))
  sparks.frustumCulled=false
  const fracture=new THREE.Group()
  const crackPoints=[]
  for(let i=0;i<7;i++){
    const a=i*Math.PI*2/7+.3,r=.065+(i%3)*.027
    const b=a+(i%2?.45:-.45)
    const x=Math.cos(a)*r,y=Math.sin(a)*r
    crackPoints.push(new THREE.Vector3(0,0,0),new THREE.Vector3(x,y,0),
      new THREE.Vector3(x,y,0),new THREE.Vector3(x+Math.cos(b)*r*.75,y+Math.sin(b)*r*.75,0),
      new THREE.Vector3(x,y,0),new THREE.Vector3(x+Math.cos(a-.8)*r*.43,y+Math.sin(a-.8)*r*.43,0))
  }
  const cracks=new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(crackPoints),
    new THREE.LineBasicMaterial({color:0xff8b30,transparent:true,opacity:.6,depthWrite:false,blending:THREE.AdditiveBlending}))
  fracture.add(cracks)
  group.add(ray,glow,impact,hotSpot,sparks,fracture)
  return {group,ray,glow,impact,hotSpot,sparks,fracture,cracks,sparkPositions,sparkColors}
}

export function updateMiningBeam(effect,start,endpoint,contact,time,progress=0){
  effect.group.visible=!!(start&&endpoint)
  if(!start||!endpoint)return
  const end=new THREE.Vector3(endpoint.x,endpoint.y,endpoint.z)
  const delta=end.clone().sub(start),length=delta.length()
  if(length<.001){effect.group.visible=false;return}
  const dir=delta.normalize(),rotation=new THREE.Quaternion().setFromUnitVectors(UP,dir)
  const flicker=.85+.14*Math.sin(time*.042)+.08*Math.sin(time*.123)
  for(const beam of [effect.ray,effect.glow]){
    beam.position.copy(start).lerp(end,.5)
    beam.quaternion.copy(rotation)
    beam.scale.set(flicker,length,flicker)
  }
  effect.impact.visible=effect.hotSpot.visible=effect.sparks.visible=effect.fracture.visible=!!contact
  if(!contact)return
  const normal=endpoint.normal??dir.clone().negate()
  const surface=end.clone().addScaledVector(normal,.022)
  const tangent=new THREE.Vector3().crossVectors(Math.abs(normal.y)>.9?Z:UP,normal).normalize()
  const bitangent=new THREE.Vector3().crossVectors(normal,tangent).normalize()
  effect.impact.position.copy(surface);effect.hotSpot.position.copy(surface)
  effect.impact.scale.setScalar((.28+.13*clamp(progress))*flicker)
  effect.hotSpot.scale.setScalar(.09*flicker)
  effect.fracture.position.copy(surface).addScaledVector(normal,.013)
  effect.fracture.quaternion.setFromUnitVectors(Z,normal)
  effect.fracture.scale.setScalar(.25+.75*clamp(progress))
  effect.cracks.material.opacity=.24+.64*clamp(progress)
  for(let i=0;i<28;i++){
    const s=sparkSample(i,time*.001)
    const v=normal.clone().multiplyScalar(s.speed)
      .addScaledVector(tangent,Math.cos(s.angle)*s.spread)
      .addScaledVector(bitangent,Math.sin(s.angle)*s.spread)
    const head=surface.clone().addScaledVector(v,s.age)
    head.y-=2.9*s.age*s.age
    const tail=surface.clone().addScaledVector(v,Math.max(0,s.age-.037))
    const tailAge=Math.max(0,s.age-.037);tail.y-=2.9*tailAge*tailAge
    const k=i*6
    effect.sparkPositions.set([head.x,head.y,head.z,tail.x,tail.y,tail.z],k)
    const b=s.brightness
    effect.sparkColors.set([b,b*.71,b*.23,b*.48,b*.12,0],k)
  }
  effect.sparks.geometry.attributes.position.needsUpdate=true
  effect.sparks.geometry.attributes.color.needsUpdate=true
}

export const BREAKUP_MS=850
export function createMineralBreakup(node,art,time){
  const group=new THREE.Group()
  group.position.set(node.x,node.y+.58,node.z)
  const iron=node.item_id==="iron_ore",seed=visualHash(node.id)
  const material=new THREE.MeshStandardMaterial({color:iron?0x725347:0x969187,map:art.albedo,
    roughness:.92,transparent:true})
  const chunks=new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1,0),material,14)
  chunks.frustumCulled=false
  const dust=new THREE.Sprite(new THREE.SpriteMaterial({map:art.glow,color:iron?0x9a745d:0xb7aea0,
    transparent:true,opacity:.36,depthWrite:false}))
  group.add(chunks,dust)
  const fragments=Array.from({length:14},(_,i)=>fragmentSample(seed,i))
  const burst={group,chunks,dust,fragments,started:time,tmp:new THREE.Object3D()}
  updateMineralBreakup(burst,time)
  return burst
}
export function updateMineralBreakup(burst,time){
  const elapsed=Math.max(0,time-burst.started),t=elapsed*.001,fade=clamp(elapsed/BREAKUP_MS)
  if(fade>=1)return false
  for(let i=0;i<burst.fragments.length;i++){
    const f=burst.fragments[i],tmp=burst.tmp
    tmp.position.set(f.x*t,f.y*t-3.8*t*t,f.z*t)
    tmp.rotation.set(f.rotation+t*4,f.rotation+t*6,f.rotation+t*3)
    tmp.scale.set(f.size*(1-fade*.7),f.size*.72*(1-fade*.7),f.size*.88*(1-fade*.7))
    tmp.updateMatrix();burst.chunks.setMatrixAt(i,tmp.matrix)
  }
  burst.chunks.instanceMatrix.needsUpdate=true
  burst.chunks.material.opacity=1-fade*fade
  burst.dust.scale.setScalar(.48+fade*1.65)
  burst.dust.position.y=.12+fade*.36
  burst.dust.material.opacity=.34*(1-fade)
  return true
}
