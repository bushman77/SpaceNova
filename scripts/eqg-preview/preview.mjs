import * as THREE from "three"
import {OrbitControls} from "three/addons/controls/OrbitControls.js"
import {loadEqgScene} from "/game/eqg_scene.mjs"

const status=document.getElementById("status"),buttons=["site","fit","ground","wire"].map(id=>document.getElementById(id))
let loaded,renderer,controls,frame=0,closed=false
function say(text){status.textContent=text}
function cleanup(){
  if(closed)return;closed=true
  cancelAnimationFrame(frame);controls?.dispose();loaded?.dispose();renderer?.dispose()
}
window.addEventListener("pagehide",cleanup,{once:true})
async function start(){
  const response=await fetch("/manifest.json",{cache:"no-store"})
  if(!response.ok)throw Error("Could not read local archive manifest")
  const manifest=await response.json()
  say("Downloading local archive · "+(manifest.bytes/1048576).toFixed(2)+" MiB")
  const file=await fetch("/zone.eqg",{cache:"no-store"})
  if(!file.ok)throw Error("Could not read local EQG")
  const bytes=await file.arrayBuffer()
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),v=>v.toString(16).padStart(2,"0")).join("")
  if(bytes.byteLength!==manifest.bytes||hash!==manifest.sha256)throw Error("Archive checksum changed")
  say("Verified SHA-256 · decoding geometry and textures…")
  loaded=await loadEqgScene(bytes,manifest.zone)
  if(closed){loaded.dispose();return}
  const scene=new THREE.Scene();scene.background=new THREE.Color(0x9ab5cc)
  renderer=new THREE.WebGLRenderer({antialias:true})
  renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,1.5))
  renderer.setSize(innerWidth,innerHeight)
  document.body.appendChild(renderer.domElement)
  const camera=new THREE.PerspectiveCamera(60,innerWidth/innerHeight,0.5,60000)
  controls=new OrbitControls(camera,renderer.domElement)
  controls.enableDamping=true;controls.minDistance=2;controls.maxDistance=35000
  const ambient=new THREE.HemisphereLight(0xc5ddff,0x635c42,2.0),sun=new THREE.DirectionalLight(0xfff4da,2)
  sun.position.set(-500,1000,600);scene.add(ambient,sun,loaded.group)
  const center=loaded.bounds.getCenter(new THREE.Vector3()),size=loaded.bounds.getSize(new THREE.Vector3())
  function pose(target,offset){controls.target.copy(target);camera.position.copy(target).add(offset);controls.update()}
  function site(){pose(new THREE.Vector3(0,0,0),new THREE.Vector3(120,100,150))}
  buttons[0].onclick=site
  buttons[1].onclick=()=>{const s=Math.max(size.x,size.z,size.y);pose(center,new THREE.Vector3(s*.65,s*.8,s*.65))}
  buttons[2].onclick=()=>pose(new THREE.Vector3(0,4,0),new THREE.Vector3(30,5,45))
  buttons[3].onclick=()=>{for(const m of loaded.mesh.material)m.wireframe=!m.wireframe}
  buttons.forEach(b=>b.disabled=false);site()
  window.addEventListener("resize",()=>{camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight)})
  function draw(){if(closed)return;controls.update();renderer.render(scene,camera);frame=requestAnimationFrame(draw)}
  draw()
  say(manifest.zone+" · "+loaded.stats.triangles.toLocaleString()+" triangles · "+loaded.stats.materials+" materials · "+loaded.stats.textures+" textures · SHA-256 verified · NOT PUBLISHED")
}
start().catch(error=>{console.error(error);say("EQG preview failed: "+error.message);cleanup()})
