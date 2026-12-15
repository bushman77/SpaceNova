import * as THREE from "three"
import {GLTFLoader} from "three/addons/loaders/GLTFLoader.js"
import {equipmentPreviewPose} from "./equipment_placement_preview.mjs"

export function equipmentProposal(pose, rotation=0) {
  return {
    x: Math.round((pose.x+2.5*Math.sin(pose.yaw))*20)/20,
    z: Math.round((pose.z-2.5*Math.cos(pose.yaw))*20)/20,
    yaw: Math.atan2(Math.sin(pose.yaw+rotation),Math.cos(pose.yaw+rotation)),
  }
}

export async function readEquipmentAsset(descriptor, invoke=globalThis.__TAURI__?.core?.invoke) {
  const digest=descriptor.model_sha256,size=descriptor.model_bytes
  if(!/^[a-f0-9]{64}$/.test(digest)||!Number.isSafeInteger(size)||size<20||size>16*1024*1024)
    throw Error("Invalid equipment revision")
  const bytes=await readEquipmentDigest(digest,invoke)
  if(bytes.byteLength!==size)throw Error("Equipment size mismatch")
  return bytes
}

export async function readEquipmentDigest(digest, invoke=globalThis.__TAURI__?.core?.invoke) {
  if(typeof digest!=="string"||!/^[a-f0-9]{64}$/.test(digest))throw Error("Invalid equipment revision")
  if(typeof invoke!=="function")throw Error("Equipment assets require the installed desktop client")
  const raw=await invoke("equipment_asset_read",{digest})
  const bytes=raw instanceof ArrayBuffer?new Uint8Array(raw):raw instanceof Uint8Array?raw:Array.isArray(raw)?Uint8Array.from(raw):null
  if(!bytes||bytes.byteLength<20||bytes.byteLength>16*1024*1024)throw Error("Invalid equipment size")
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),b=>b.toString(16).padStart(2,"0")).join("")
  if(hash!==digest)throw Error("Equipment SHA-256 mismatch")
  return bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength)
}

function request(channel,event,payload){
  return new Promise((resolve,reject)=>channel.push(event,payload,5000)
    .receive("ok",resolve).receive("error",r=>reject(Error(r?.reason||"Equipment unavailable")))
    .receive("timeout",()=>reject(Error("Equipment request timed out"))))
}
export function disposeEquipmentModel(object){
  if(!object)return
  object.removeFromParent()
  const geometry=new Set(),materials=new Set(),textures=new Set()
  object.traverse(o=>{
    if(o.geometry)geometry.add(o.geometry)
    for(const m of [].concat(o.material||[])){
      materials.add(m)
      for(const value of Object.values(m))if(value?.isTexture)textures.add(value)
    }
  })
  for(const g of geometry)g.dispose()
  for(const m of materials)m.dispose()
  for(const t of textures)t.dispose()
}
function same(a,b){return a&&b&&a.id===b.id&&a.interior===b.interior&&a.channel===b.channel}

export class EquipmentGhost {
  constructor({root,context,focus}){
    this.context=context;this.focus=focus;this.generation=0;this.active=null
    this.panel=root.querySelector("#equipment-placement-preview")
    this.status=root.querySelector("#equipment-preview-status")
    this.rotate=root.querySelector("#equipment-preview-rotate")
    this.survey=root.querySelector("#equipment-preview-survey")
    this.rotate?.addEventListener("click",()=>{if(this.active?.model){this.active.rotation+=Math.PI/12;this.active.checked=null;this.frame()}this.focus?.()})
    this.survey?.addEventListener("click",()=>this.check())
    root.querySelector("#equipment-preview-cancel")?.addEventListener("click",()=>{this.cancel();this.focus?.()})
    window.addEventListener("keydown",e=>{
      if(this.active&&e.code==="Escape"){e.preventDefault();e.stopImmediatePropagation();this.cancel();this.focus?.()}
    },true)
  }
  available(){return !!this.panel&&!!this.context()}
  message(text){if(this.status)this.status.textContent=text}
  cancel(){
    this.generation++
    disposeEquipmentModel(this.active?.group)
    this.active=null
    if(this.panel)this.panel.hidden=true
  }
  async start(item){
    this.cancel()
    const ctx=this.context()
    if(!ctx||!this.panel)return
    const token=this.generation
    const state={ctx,rotation:0,entry:item.id,checked:null}
    this.active=state;this.panel.hidden=false
    this.rotate.disabled=this.survey.disabled=true
    this.message("Reading owned equipment revision…")
    let model
    try{
      const descriptor=await request(ctx.channel,"equipment_preview_asset",{entry_id:item.id})
      if(descriptor.entry_id!==item.id||descriptor.surface_revision!==ctx.id)throw Error("Equipment context changed")
      const bytes=await readEquipmentAsset(descriptor)
      if(token!==this.generation||!same(ctx,this.context()))return
      const gltf=await new GLTFLoader().parseAsync(bytes,"")
      model=gltf.scene
      if(token!==this.generation||!same(ctx,this.context())){disposeEquipmentModel(model);return}
      const [w,h,d]=descriptor.collision.size_m
      if(![w,h,d].every(v=>Number.isFinite(v)&&v>=.05&&v<=30))throw Error("Invalid equipment collider")
      const bounds=new THREE.Box3().setFromObject(model),eps=.001
      if(bounds.isEmpty()||bounds.min.x< -w/2-eps||bounds.max.x>w/2+eps||
         bounds.min.y< -eps||bounds.max.y>h+eps||bounds.min.z< -d/2-eps||bounds.max.z>d/2+eps)
        throw Error("Equipment model exceeds collision envelope")
      model.traverse(o=>{if(o.isMesh)for(const m of [].concat(o.material)){m.transparent=true;m.opacity=.48;m.depthWrite=false}})
      const group=new THREE.Group(),box=new THREE.BoxGeometry(w,h,d)
      const outline=new THREE.LineSegments(new THREE.EdgesGeometry(box),new THREE.LineBasicMaterial({color:0x41de99}))
      box.dispose();outline.position.y=h/2
      group.add(model,outline);ctx.interior.node.add(group)
      Object.assign(state,{descriptor,group,model,outline})
      this.rotate.disabled=false
      this.frame()
    }catch(error){
      if(model&&!state.group)disposeEquipmentModel(model)
      if(token!==this.generation)return
      this.message("Preview unavailable: "+(error?.message||String(error)))
    }
  }
  frame(){
    const state=this.active
    if(!state)return
    const ctx=this.context()
    if(!same(state.ctx,ctx)){this.cancel();return}
    if(!state.group)return
    const proposal=equipmentProposal(ctx.pose,state.rotation)
    const pose=equipmentPreviewPose(state.descriptor,proposal,ctx.pose,ctx.world,ctx.world.placementBounds||[])
    const key=JSON.stringify(proposal)
    if(state.key!==key){state.key=key;state.checked=null}
    state.proposal=proposal;state.pose=pose
    state.group.position.set(proposal.x,pose?.y??ctx.world.ground(proposal.x,proposal.z)??ctx.pose.y,proposal.z)
    state.group.rotation.y=proposal.yaw
    state.outline.material.color.setHex(pose?0x41de99:0xef5350)
    this.survey.disabled=!pose||!!state.busy
    if(!state.busy)this.message(state.checked||(pose?"Local candidate valid · check with server":"Local placement blocked"))
  }
  async check(){
    const s=this.active,ctx=this.context()
    if(!s?.pose||s.busy||!same(s.ctx,ctx))return
    const key=s.key;s.busy=true;this.survey.disabled=true;this.message("Checking authoritative position…")
    try{
      const r=await request(ctx.channel,"equipment_placement_preview",{entry_id:s.entry,...s.proposal})
      if(this.active!==s||s.key!==key)return
      if(r.model_sha256!==s.descriptor.model_sha256||r.manifest_sha256!==s.descriptor.manifest_sha256)
        throw Error("Equipment revision changed")
      s.checked="Server survey passed · confirmation not enabled"
    }catch(error){
      if(this.active===s&&s.key===key)s.checked="Server rejected: "+(error?.message||String(error))
    }finally{
      if(this.active===s){s.busy=false;this.frame();this.focus?.()}
    }
  }
}
