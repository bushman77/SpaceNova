import * as THREE from "three"
import {CUTTER_EYE_HEIGHT,viewDirection} from "./surface_cutter.mjs"

// Original compact industrial cutting head, built from rounded machined
// components so its profile and silhouette remain readable in first person.
const NOZZLE_Z=-.283
function machinedBox(w,h,d){
  const bevel=Math.min(.012,w*.14,h*.14,d*.20),x=w/2-bevel,y=h/2-bevel
  const r=Math.min(.012,x*.65,y*.65)
  const shape=new THREE.Shape()
  shape.moveTo(-x+r,-y);shape.lineTo(x-r,-y);shape.quadraticCurveTo(x,-y,x,-y+r)
  shape.lineTo(x,y-r);shape.quadraticCurveTo(x,y,x-r,y);shape.lineTo(-x+r,y)
  shape.quadraticCurveTo(-x,y,-x,y-r);shape.lineTo(-x,-y+r);shape.quadraticCurveTo(-x,-y,-x+r,-y)
  const depth=d-2*bevel
  const geo=new THREE.ExtrudeGeometry(shape,{depth,bevelEnabled:true,bevelSegments:2,
    bevelThickness:bevel,bevelSize:bevel,curveSegments:3,steps:1})
  geo.translate(0,0,-depth/2)
  return geo
}
export function createCutterView(){
  const root=new THREE.Group()
  root.name="groundside-basic-cutter-view"
  const tool=new THREE.Group(),sight=new THREE.Group()
  root.add(tool,sight)
  const steel=new THREE.MeshStandardMaterial({color:0x53616a,metalness:.46,roughness:.47})
  const painted=new THREE.MeshStandardMaterial({color:0xa77a32,metalness:.12,roughness:.52})
  const ceramic=new THREE.MeshStandardMaterial({color:0x263136,roughness:.83})
  const silver=new THREE.MeshStandardMaterial({color:0x9aa5a9,metalness:.55,roughness:.41})
  const grip=new THREE.MeshStandardMaterial({color:0x2e3335,roughness:.94})
  const inset=new THREE.MeshStandardMaterial({color:0x141c20,roughness:.64})
  const copper=new THREE.MeshStandardMaterial({color:0x9c6844,metalness:.42,roughness:.55})
  const emitter=new THREE.MeshStandardMaterial({color:0xffb658,emissive:0xff8c25,emissiveIntensity:.25,roughness:.45})
  const box=(w,h,d,x,y,z,material,bevel=true)=>{
    const mesh=new THREE.Mesh(bevel?machinedBox(w,h,d):new THREE.BoxGeometry(w,h,d),material)
    mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  const cylinder=(r,h,x,y,z,material,r2=r)=>{
    const mesh=new THREE.Mesh(new THREE.CylinderGeometry(r,r2,h,24),material)
    mesh.rotation.x=Math.PI/2;mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  const ring=(r,t,x,y,z,material)=>{
    const mesh=new THREE.Mesh(new THREE.TorusGeometry(r,t,7,24),material)
    mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  // Narrow, bevelled housing, insulating handle and replaceable cutting head.
  box(.151,.129,.275,0,0,.015,steel)
  box(.163,.110,.172,0,.011,.027,painted)
  box(.144,.117,.036,0,0,.158,ceramic)
  box(.123,.098,.032,0,0,.178,inset)
  box(.086,.124,.083,0,-.105,.078,grip).rotation.x=-.14
  box(.107,.032,.10,0,-.164,.083,ceramic)
  for(let i=0;i<4;i++)box(.087,.006,.075,0,-.083-i*.016,.08,inset,false)
  // Machined collar, heat-sink rings, nozzle liner, inset hot emitter.
  box(.13,.104,.078,0,0,-.155,ceramic)
  cylinder(.046,.047,0,0,-.202,steel,.056)
  for(let i=0;i<4;i++)ring(.043,.004,0,0,-.198-i*.013,copper)
  cylinder(.038,.038,0,0,-.257,silver,.045)
  cylinder(.029,.008,0,0,-.278,inset)
  ring(.026,.004,0,0,-.282,ceramic)
  cylinder(.018,.004,0,0,-.280,emitter)
  // Side guards, ventilation slots, fasteners and a functional status display.
  for(const sign of [-1,1]){
    box(.019,.086,.182,sign*.078,-.013,.014,ceramic)
    box(.009,.022,.143,sign*.091,.023,-.008,silver)
    box(.014,.037,.075,sign*.075,.036,-.146,painted)
    box(.015,.052,.054,sign*.076,-.021,.113,steel)
    for(let i=0;i<6;i++)box(.006,.038,.008,sign*.091,-.019,-.059+i*.020,inset,false)
    for(const z of [-.094,.096]){
      const screw=cylinder(.009,.006,sign*.091,-.025,z,silver)
      screw.rotation.z=Math.PI/2;screw.rotation.x=0
      const slot=box(.0015,.003,.011,sign*.095,-.025,z,inset,false)
      slot.rotation.x=.37
    }
  }
  box(.104,.018,.083,0,.076,.083,ceramic)
  box(.084,.005,.062,0,.087,.083,inset)
  const chargeBars=[]
  for(let i=0;i<5;i++){
    const mat=new THREE.MeshBasicMaterial({color:0x4ac6b5})
    chargeBars.push(box(.010,.003,.039,(i-2)*.014,.091,.083,mat,false))
  }

  const marks=new THREE.MeshBasicMaterial({color:0xd6e8ec,transparent:true,opacity:.88,depthTest:false,depthWrite:false})
  const mark=(w,h,x,y)=>{
    const mesh=new THREE.Mesh(new THREE.PlaneGeometry(w,h),marks)
    mesh.position.set(x,y,0);mesh.renderOrder=900;sight.add(mesh)
  }
  mark(.024,.004,-.052,0);mark(.024,.004,.052,0)
  mark(.004,.024,0,.052);mark(.004,.024,0,-.052)
  mark(.006,.006,0,0)
  const points=[]
  for(let i=0;i<=48;i++){
    const a=Math.PI/2-i*Math.PI*2/48
    points.push(new THREE.Vector3(Math.cos(a)*.083,Math.sin(a)*.083,.001))
  }
  const arcGeometry=new THREE.BufferGeometry().setFromPoints(points)
  const arc=new THREE.Line(arcGeometry,new THREE.LineBasicMaterial({color:0xffc36a,depthTest:false,depthWrite:false}))
  arc.renderOrder=901;arc.visible=false;sight.add(arc)
  root.visible=false
  return {root,tool,sight,marks,arc,emitter,chargeBars}
}

export function updateCutterView(view,pose,{ready=false,charge=0,hit=null,firing=false,cutting=false,progress=0}={}){
  const {root,tool,sight,marks,arc,emitter,chargeBars}=view
  if(!pose||![pose.x,pose.y,pose.z,pose.yaw,pose.pitch].every(Number.isFinite)){
    root.visible=false;return null
  }
  root.visible=true
  const eye=new THREE.Vector3(pose.x,pose.y+CUTTER_EYE_HEIGHT,pose.z)
  tool.rotation.set(pose.pitch,-pose.yaw,0,"YXZ")
  tool.position.set(.229,-.222,-.62).applyQuaternion(tool.quaternion).add(eye)
  const direction=viewDirection(pose)
  const depth=hit?Math.max(.65,hit.distance):2.5
  sight.rotation.copy(tool.rotation)
  sight.position.copy(eye).addScaledVector(new THREE.Vector3(direction.x,direction.y,direction.z),depth)
  sight.scale.setScalar(depth/2.5)
  marks.color.setHex(firing?0xffc36a:hit&&ready?0x76f3d5:ready?0xd6e8ec:0xcc925f)
  arc.visible=cutting
  arc.geometry.setDrawRange(0,Math.max(1,1+Math.floor(48*Math.max(0,Math.min(1,progress)))))
  emitter.emissiveIntensity=firing ? 2.5 : ready ? .6 : 0
  chargeBars.forEach((bar,i)=>bar.material.color.setHex(charge>(i/5)?0x4ac6b5:0x263439))
  // Origin in the same regional coordinates as the deposit meshes.
  return new THREE.Vector3(0,0,NOZZLE_Z).applyQuaternion(tool.quaternion).add(tool.position)
}
