import * as THREE from "three"
import {GLTFLoader} from "three/addons/loaders/GLTFLoader.js"
import {OrbitControls} from "three/addons/controls/OrbitControls.js"
import {unzlibSync} from "three/addons/libs/fflate.module.js"
import {readStaticEqg} from "/game/eqg_archive.mjs"
import {createEqgScene} from "/game/eqg_scene.mjs"
import {createLocalCollision} from "/game/compiled_local_collision.mjs"
import {equipmentPreviewPose} from "/game/equipment_placement_preview.mjs"

const canvas=document.querySelector("#scene"),status=document.querySelector("#status")
const rotate=document.querySelector("#rotate"),reset=document.querySelector("#reset")
const scene=new THREE.Scene();scene.background=new THREE.Color(0xa9cfea)
const renderer=new THREE.WebGLRenderer({canvas,antialias:true});renderer.setPixelRatio(Math.min(devicePixelRatio,1.5))
const camera=new THREE.PerspectiveCamera(55,1,.05,1500)
const controls=new OrbitControls(camera,canvas);controls.enableDamping=true;controls.maxPolarAngle=Math.PI/2-.03
const pilot={x:0,z:8}
camera.position.set(7,7,16);controls.target.set(0,0,8);controls.update()
scene.add(new THREE.HemisphereLight(0xc5ddff,0x635c42,2))
const sun=new THREE.DirectionalLight(0xfff4da,2);sun.position.set(-500,1000,600);scene.add(sun)
function resize(){const w=Math.max(1,canvas.clientWidth),h=Math.max(1,canvas.clientHeight);renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix()}
window.addEventListener("resize",resize);resize()
renderer.setAnimationLoop(()=>{controls.update();renderer.render(scene,camera)})
function ring(r,color){const m=new THREE.Mesh(new THREE.RingGeometry(r*.98,r,64),new THREE.MeshBasicMaterial({color,side:THREE.DoubleSide}));m.rotation.x=-Math.PI/2;return m}
async function bytes(url,sha,size){
  const response=await fetch(url);if(!response.ok)throw Error("Missing "+url)
  const data=await response.arrayBuffer()
  if(data.byteLength!==size)throw Error("Size mismatch: "+url)
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",data)),b=>b.toString(16).padStart(2,"0")).join("")
  if(hash!==sha)throw Error("SHA-256 mismatch: "+url)
  return data
}
async function main(){
  const response=await fetch("/manifest.json");if(!response.ok)throw Error("Missing preview manifest")
  const meta=await response.json(),manifest=meta.equipment
  status.textContent="Verifying EQG…"
  const archive=await bytes("/terrain.eqg",meta.world.sha256,meta.world.bytes)
  const decoded=await readStaticEqg(archive,"continental_gateway",{inflate:(data,size)=>{const raw=unzlibSync(data);if(raw.length!==size)throw Error("EQG block length mismatch");return raw},onProgress:(n,t)=>{status.textContent="Decoding EQG "+Math.floor(n/t*100)+"%";return new Promise(r=>setTimeout(r,0))}})
  const world=createLocalCollision(decoded),loaded=await createEqgScene(decoded,{onProgress:(n,t)=>status.textContent="Loading terrain textures "+n+"/"+t})
  scene.add(loaded.group)
  const py=world.ground(pilot.x,pilot.z)
  if(py===null)throw Error("Preview pilot spawn has no ground support")
  const marker=new THREE.Mesh(new THREE.CylinderGeometry(.3,.3,1.8,20),new THREE.MeshBasicMaterial({color:0x3388ff,transparent:true,opacity:.65}))
  marker.position.set(pilot.x,py+.9,pilot.z);scene.add(marker)
  const reach=ring(4,0xffce42);reach.position.set(pilot.x,py+.035,pilot.z);scene.add(reach)
  status.textContent="Verifying and decoding equipment…"
  const data=await bytes("/equipment.glb",manifest.glb_sha256,manifest.glb_bytes)
  const {scene:model}=await new GLTFLoader().parseAsync(data,"")
  const bounds=new THREE.Box3().setFromObject(model),[w,h,d]=manifest.collision.size_m,eps=.001
  if(bounds.isEmpty()||bounds.min.x < -w/2-eps||bounds.max.x>w/2+eps||bounds.min.y< -eps||bounds.max.y>h+eps||bounds.min.z< -d/2-eps||bounds.max.z>d/2+eps)throw Error("Decoded model exceeds collision envelope")
  let textured=false;model.traverse(o=>{if(o.isMesh)for(const m of [].concat(o.material))if(m.map&&m.map.image)textured=true})
  if(!textured)throw Error("GLB decoded without base-colour texture")
  const ghost=model.clone(true),materials=[]
  ghost.traverse(o=>{if(o.isMesh){const copy=m=>{const n=m.clone();n.transparent=true;n.opacity=.48;n.depthWrite=false;materials.push(n);return n};o.material=Array.isArray(o.material)?o.material.map(copy):copy(o.material)}})
  scene.add(ghost);ghost.visible=false
  // The collider wireframe rotates with the model, rather than the conservative AABB.
  const outline=new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(w,h,d)),new THREE.LineBasicMaterial({color:0x41de99}))
  scene.add(outline);outline.visible=false
  const interaction=ring(manifest.interaction.radius_m,0x41de99);scene.add(interaction);interaction.visible=false
  const ray=new THREE.Raycaster(),mouse=new THREE.Vector2(),plane=new THREE.Plane(new THREE.Vector3(0,1,0),-py),point=new THREE.Vector3()
  let yaw=0,pose=null,proposal=null,start=null
  const placed=[]
  function update(){
    if(!proposal)return
    pose=equipmentPreviewPose(manifest,{...proposal,yaw},pilot,world,placed.map(p=>p.pose.bounds))
    const y=pose?.y??world.ground(proposal.x,proposal.z)??py
    ghost.visible=outline.visible=true;ghost.position.set(proposal.x,y,proposal.z);ghost.rotation.y=yaw
    outline.position.set(proposal.x,y+h/2,proposal.z);outline.rotation.y=yaw;outline.material.color.setHex(pose?0x41de99:0xef5350)
    for(const m of materials){if(m.emissive)m.emissive.setHex(pose?0x062c13:0x5b0808)}
    interaction.visible=!!pose;if(pose)interaction.position.set(pose.anchor.x,pose.y+.045,pose.anchor.z)
    status.textContent=pose?"Valid advisory preview · click to place · yaw "+Math.round(yaw*180/Math.PI)+"°":"Placement blocked (reach, ground, overlap or clearance)"
  }
  function pointer(e){
    const rect=canvas.getBoundingClientRect();mouse.set((e.clientX-rect.left)/rect.width*2-1,-(e.clientY-rect.top)/rect.height*2+1)
    ray.setFromCamera(mouse,camera)
    if(!ray.ray.intersectPlane(plane,point))return
    proposal={x:Math.round(point.x*20)/20,z:Math.round(point.z*20)/20};update()
  }
  canvas.addEventListener("pointermove",e=>{if(!e.buttons)pointer(e)})
  canvas.addEventListener("pointerdown",e=>{if(e.button===0)start=[e.clientX,e.clientY]})
  canvas.addEventListener("pointerup",e=>{
    if(e.button!==0||!start)return
    const click=Math.hypot(e.clientX-start[0],e.clientY-start[1])<5;start=null
    if(!click)return
    pointer(e)
    if(!pose)return
    if(placed.length>=20){status.textContent="Preview limit reached; clear placed previews.";return}
    const instance=model.clone(true);instance.position.set(pose.x,pose.y,pose.z);instance.rotation.y=pose.yaw
    scene.add(instance);placed.push({pose,instance});ghost.visible=outline.visible=interaction.visible=false
    proposal=null;pose=null;status.textContent="Placed "+placed.length+" temporary preview(s). Nothing saved to the game."
  })
  function turn(){yaw=Math.atan2(Math.sin(yaw+Math.PI/12),Math.cos(yaw+Math.PI/12));update()}
  rotate.onclick=turn;reset.onclick=()=>{for(const p of placed)scene.remove(p.instance);placed.length=0;update();status.textContent="Cleared temporary previews."}
  window.addEventListener("keydown",e=>{if(e.code==="KeyR"&&!e.repeat)turn();if(e.code==="Escape"){proposal=null;pose=null;ghost.visible=outline.visible=interaction.visible=false}})
  rotate.disabled=reset.disabled=false
  status.textContent="Textured equipment and EQG verified · move mouse inside yellow reach ring"
}
main().catch(e=>{status.textContent="Preview failed: "+e.message;console.error(e)})
