import * as THREE from "three"
import {CUTTER_EYE_HEIGHT} from "./surface_cutter.mjs"

// Original portable layout projector: wide teal casing, three optical
// apertures, reinforced grip and a rear status screen. The ghost is a separate
// world-space object; this model only represents the selected held tool.
export function createProjectorView(){
  const root=new THREE.Group(),tool=new THREE.Group()
  root.name="groundside-construction-projector-view";root.add(tool);root.visible=false
  const body=new THREE.MeshStandardMaterial({color:0x397e83,metalness:.35,roughness:.45})
  const alloy=new THREE.MeshStandardMaterial({color:0x859b9f,metalness:.55,roughness:.43})
  const dark=new THREE.MeshStandardMaterial({color:0x212b31,roughness:.74})
  const grip=new THREE.MeshStandardMaterial({color:0x19262b,roughness:.94})
  const amber=new THREE.MeshStandardMaterial({color:0xb89149,roughness:.53})
  const glass=new THREE.MeshBasicMaterial({color:0x346f77})
  const indicator=new THREE.MeshBasicMaterial({color:0x526269})
  function box(w,h,d,x,y,z,mat){
    const mesh=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),mat)
    mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  function lens(r,d,x,y,z,mat){
    const mesh=new THREE.Mesh(new THREE.CylinderGeometry(r,r,d,24),mat)
    mesh.rotation.x=Math.PI/2;mesh.position.set(x,y,z);tool.add(mesh);return mesh
  }
  // Layered case and contrasting replaceable projector head.
  box(.185,.125,.24,0,0,.02,dark)
  box(.202,.10,.19,0,.015,.015,body)
  box(.212,.105,.075,0,.007,-.142,alloy)
  box(.197,.086,.022,0,.007,-.188,dark)
  for(const x of [-.06,0,.06]){
    lens(.027,.018,x,.008,-.205,alloy)
    lens(.020,.008,x,.008,-.217,glass)
  }
  // Distinct rear-facing screen and battery indicator visible to the player.
  box(.16,.082,.028,0,.005,.151,alloy)
  box(.134,.062,.012,0,.007,.172,dark)
  box(.111,.038,.006,0,.015,.181,glass)
  const bars=[]
  for(let i=0;i<5;i++){
    const m=new THREE.MeshBasicMaterial({color:0x526269})
    bars.push(box(.014,.010,.005,(i-2)*.022,-.009,.182,m))
  }
  box(.014,.013,.006,.067,.023,.183,indicator)
  box(.082,.138,.09,0,-.108,.068,grip).rotation.x=-.16
  box(.104,.03,.104,0,-.178,.08,dark)
  for(const side of [-1,1]){
    box(.018,.062,.153,side*.101,-.009,.021,dark)
    box(.012,.021,.123,side*.111,.031,.009,amber)
    for(let i=0;i<4;i++)box(.006,.032,.008,side*.113,-.008,-.033+i*.024,alloy)
  }
  box(.106,.018,.09,0,.071,.04,dark)
  box(.078,.005,.058,0,.083,.04,glass)
  return {root,tool,glass,indicator,bars}
}

export function updateProjectorView(view,pose,{charge=0,ready=false,projecting=false}={}){
  if(!pose||![pose.x,pose.y,pose.z,pose.yaw,pose.pitch].every(Number.isFinite)){
    view.root.visible=false;return
  }
  const {root,tool,glass,indicator,bars}=view
  root.visible=true
  tool.rotation.set(pose.pitch,-pose.yaw,0,"YXZ")
  const eye=new THREE.Vector3(pose.x,pose.y+CUTTER_EYE_HEIGHT,pose.z)
  tool.position.set(.25,-.23,-.60).applyQuaternion(tool.quaternion).add(eye)
  glass.color.setHex(projecting?0x91ffdf:ready?0x55cfc4:0x346f77)
  indicator.color.setHex(projecting?0x80ffbf:ready?0x53dfb3:0xbb8249)
  bars.forEach((bar,i)=>bar.material.color.setHex(charge>i/5?0x60cfc5:0x263439))
}
