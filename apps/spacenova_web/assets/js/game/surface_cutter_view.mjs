import * as THREE from "three"
import {CUTTER_EYE_HEIGHT,viewDirection} from "./surface_cutter.mjs"

// Original, metre-scale temporary industrial cutter; not a firearm or
// an imported game asset. All parts share the avatar's view orientation.
export function createCutterView(){
  const root=new THREE.Group()
  root.name="groundside-basic-cutter-view"
  const tool=new THREE.Group(), sight=new THREE.Group()
  root.add(tool,sight)
  const steel=new THREE.MeshStandardMaterial({color:0x293741,metalness:.6,roughness:.42})
  const orange=new THREE.MeshStandardMaterial({color:0xd49a30,metalness:.15,roughness:.6})
  const ceramic=new THREE.MeshStandardMaterial({color:0x151d22,roughness:.75})
  const silver=new THREE.MeshStandardMaterial({color:0x8f9ca3,metalness:.75,roughness:.35})
  const grip=new THREE.MeshStandardMaterial({color:0x222b31,roughness:.95})
  const emitter=new THREE.MeshStandardMaterial({color:0xffb658,emissive:0xff8c25,emissiveIntensity:.25,roughness:.45})
  const box=(w,h,d,x,y,z,material)=>{
    const mesh=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),material)
    mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  const cylinder=(r,h,x,y,z,material)=>{
    const mesh=new THREE.Mesh(new THREE.CylinderGeometry(r,r,h,12),material)
    mesh.rotation.x=Math.PI/2;mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  // Squared work-tool casing, protective cutter head, isolating grip.
  box(.18,.16,.34,0,0,0,steel)
  box(.202,.13,.21,0,.018,-.015,orange)
  box(.13,.14,.105,0,-.105,.09,grip)
  box(.18,.10,.045,0,-.168,.088,ceramic)
  box(.174,.17,.065,0,0,.158,ceramic)
  box(.16,.11,.085,0,0,-.185,silver)
  for(const sign of [-1,1]){
    box(.035,.14,.145,sign*.087,0,-.17,steel)
    box(.025,.041,.09,sign*.087,.06,-.235,orange)
    for(let i=0;i<3;i++)box(.013,.065,.014,sign*.108,-.015,.055-i*.034,ceramic)
    box(.01,.027,.16,sign*.104,.045,-.015,silver)
  }
  cylinder(.044,.045,0,0,-.252,ceramic)
  cylinder(.026,.01,0,0,-.28,emitter)
  // Charge display on the rear top, visible from the pilot's eye.
  box(.116,.012,.067,0,.094,.09,ceramic)
  const chargeBars=[]
  for(let i=0;i<5;i++){
    const mat=new THREE.MeshBasicMaterial({color:0x4ac6b5})
    chargeBars.push(box(.015,.006,.044,(i-2)*.020,.104,.09,mat))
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
  tool.position.set(.225,-.215,-.54).applyQuaternion(tool.quaternion).add(eye)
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
  return new THREE.Vector3(0,0,-.291).applyQuaternion(tool.quaternion).add(tool.position)
}
