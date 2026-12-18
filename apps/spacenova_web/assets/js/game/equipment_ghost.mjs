import {PITCH,STOREYS,graniteCost,storey} from "./storeys.mjs"
import * as THREE from "three"
import {ConstructionStrip,groupOf,groupsOf} from "./construction_strip.mjs"
import {graniteModel,piecePose} from "./granite_pieces.mjs"
import {demolitionTarget,demolitionPayload} from "./construction_demolition.mjs"
import {equipmentPreviewPose,snapClaimFoundation,claimFoundationTarget} from "./equipment_placement_preview.mjs"
import {claimRow,gridCell,cellStatus,gridAim,createConstructionGrid,updateConstructionGrid,claimSurfaces} from "./construction_grid.mjs"
import {gridRadius,CLAIM_SIZE,claimConsole,consoleFooting,createClaimAreaProjection,updateClaimAreaProjection,colorClaimArea} from "./territorial_claim.mjs"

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
export const constructionPreviewModel=graniteModel

function same(a,b){return a&&b&&a.id===b.id&&a.interior===b.interior&&a.channel===b.channel}

export class EquipmentGhost {
  constructor({root,context,focus,onClaimPlaced,getBlueprints,onBlueprint,inputBlocked}){
    this.getBlueprints=getBlueprints;this.onBlueprint=onBlueprint;this.inputBlocked=inputBlocked
    const strip=root.querySelector("#construction-strip")
    if(strip)this.strip=new ConstructionStrip(strip,choice=>{
      if(typeof choice==="number")this.cyclePiece(choice)
      else this.selectPiece(choice)
      this.focus?.()
    },name=>{
      this.selectGroup(name)
      this.focus?.()
    })
    this.context=context;this.focus=focus;this.onClaimPlaced=onClaimPlaced;this.generation=0;this.active=null
    this.panel=root.querySelector("#equipment-placement-preview")
    this.status=root.querySelector("#equipment-preview-status")
    this.title=root.querySelector("#equipment-preview-title")
    this.rotate=root.querySelector("#equipment-preview-rotate")
    this.survey=root.querySelector("#equipment-preview-survey")
    this.rotate?.addEventListener("click",()=>{if(this.active?.model){this.active.rotation+=this.active.construction?Math.PI/2:Math.PI/12;this.active.checked=null;this.frame()}this.focus?.()})
    this.survey?.addEventListener("click",()=>this.check())
    this.mode=root.querySelector("#equipment-preview-mode")
    this.hint=root.querySelector("#equipment-preview-hint")
    this.mode?.addEventListener("click",()=>this.toggleDemolition(this.active?.slot))
    this.confirm=root.querySelector("#equipment-preview-confirm")
    this.confirm?.addEventListener("click",()=>this.active?.demolition?this.demolish():this.active?.construction?this.placeFoundation():this.placeClaim())
    root.querySelector("#equipment-preview-cancel")?.addEventListener("click",()=>{this.cancel();this.focus?.()})
    window.addEventListener("wheel",e=>this.wheel(e),{capture:true,passive:false})
    window.addEventListener("keydown",e=>{
      if(this.active&&e.code==="Escape"){e.preventDefault();e.stopImmediatePropagation();this.cancel();this.focus?.()}
      if(!this.active?.construction||e.repeat||e.ctrlKey||e.altKey||e.metaKey)return
      if(e.code==="KeyZ"||e.code==="KeyC"){
        e.preventDefault();e.stopImmediatePropagation()
        this.cycleGroup(e.code==="KeyZ"?-1:1)
        this.focus?.()
      }
    },true)
  }
  cyclePiece(step){
    const s=this.active,designs=this.getBlueprints?.()
    if(!s?.construction||s.busy||this.inputBlocked?.()||!designs?.length||!Number.isInteger(step))return
    const index=designs.findIndex(b=>b.id===s.blueprintId)
    if(index<0)return
    const next=designs[(index+step%designs.length+designs.length)%designs.length]
    if(next.id!==s.blueprintId)this.startConstruction(next,s.slot)
  }
  // Picking a piece or a category directly. Both land on the same survey path
  // the wheel uses, so nothing is built without the server agreeing first.
  selectPiece(id){
    const s=this.active,designs=this.getBlueprints?.()
    if(!s?.construction||s.busy||this.inputBlocked?.()||!designs?.length)return
    const next=designs.find(b=>b.id===id)
    if(next&&next.id!==s.blueprintId)this.startConstruction(next,s.slot)
  }
  selectGroup(name){
    const designs=this.getBlueprints?.()
    this.selectPiece(designs?.find(b=>groupOf(b)===name)?.id)
  }
  // Z and C step between categories while the projector is equipped. The
  // wheel still runs through every piece, so a category is a shortcut.
  cycleGroup(step){
    const s=this.active,designs=this.getBlueprints?.()
    if(!s?.construction||s.busy||this.inputBlocked?.()||!designs?.length)return
    const groups=groupsOf(designs)
    const current=designs.find(b=>b.id===s.blueprintId)
    const at=groups.indexOf(groupOf(current))
    if(at<0||!groups.length)return
    this.selectGroup(groups[(at+step%groups.length+groups.length)%groups.length])
  }
  wheel(e){
    const s=this.active,delta=Math.abs(e.deltaX)>Math.abs(e.deltaY)?e.deltaX:e.deltaY
    if(!(s?.construction||s?.projectorClaim)||!delta||this.inputBlocked?.())return
    e.preventDefault();e.stopImmediatePropagation()
    if(s.busy)return
    // Accumulate small trackpad deltas without skipping through the entire list.
    const mode=e.ctrlKey?"lift":e.shiftKey?"turn":"select"
    if(e.timeStamp-this.wheelTime>160||this.wheelMode!==mode||
       Math.sign(delta)!==Math.sign(this.wheelDelta))this.wheelDelta=0
    this.wheelMode=mode;this.wheelTime=e.timeStamp
    this.wheelDelta+=delta
    if(!e.deltaMode&&Math.abs(this.wheelDelta)<32)return
    this.wheelDelta=0
    const step=Math.sign(delta)
    if(s.construction&&!e.ctrlKey&&!e.shiftKey){
      this.cyclePiece(step)
      return
    }
    if(!s.model)return
    if(s.blueprintId==="granite_foundation"){
      if(!e.ctrlKey||s.foundationTarget?.foundation)return
      s.lift=Math.max(-1,Math.min(18,(s.lift||0)-step))
    }else if(!e.ctrlKey)s.rotation+=step*Math.PI/(s.construction?2:12)
    else return
    s.checked=null;this.frame()
  }
  available(){return !!this.panel&&!!this.context()}
  message(text){if(this.status)this.status.textContent=text}
  cancel(){
    this.strip?.hide()
    this.wheelDelta=0
    this.generation++
    disposeEquipmentModel(this.active?.group)
    disposeEquipmentModel(this.active?.grid?.root)
    this.active=null
    if(this.panel)this.panel.hidden=true
    if(this.confirm){
      this.confirm.hidden=true
      this.confirm.classList?.remove("border-rose-500","text-rose-200")
      this.confirm.classList?.add("border-emerald-500")
    }
    if(this.mode){this.mode.hidden=true;this.mode.textContent="Demolish [X]"}
    if(this.survey)this.survey.textContent="Check placement"
    if(this.rotate)this.rotate.hidden=false
    if(this.hint)this.hint.textContent="Check placement, then confirm · Esc cancel"
  }
  async start(item,{projector=false,slot=null}={}){
    this.cancel()
    const ctx=this.context()
    if(!ctx||!this.panel)return
    const token=this.generation
    const state={ctx,rotation:0,entry:item.id,checked:null,projectorClaim:projector,slot}
    this.active=state;this.panel.hidden=false
    if(this.mode)this.mode.hidden=!projector
    if(this.title)this.title.textContent="Equipment placement preview"
    this.rotate.disabled=this.survey.disabled=true
    this.message("Reading owned equipment revision…")
    let model
    try{
      const descriptor=await request(ctx.channel,"equipment_preview_asset",{entry_id:item.id})
      if(descriptor.entry_id!==item.id||descriptor.surface_revision!==ctx.id)throw Error("Equipment context changed")
      if(descriptor.kind==="territorial_claim"){
        if(token!==this.generation||!same(ctx,this.context()))return
        model=claimConsole();model.add(consoleFooting())
        model.traverse(o=>{if(o.isMesh){o.material.transparent=true;o.material.opacity=.55;o.material.depthWrite=false}})
        const group=new THREE.Group(),claimArea=createClaimAreaProjection()
        group.add(model,claimArea.root);ctx.interior.node.add(group)
        Object.assign(state,{descriptor,group,model,claimArea,claim:true})
        if(this.title)this.title.textContent="Territorial Claim · "+CLAIM_SIZE+" × "+CLAIM_SIZE+" m"
        if(this.hint)this.hint.textContent="Walk to position · Scroll rotates · Check placement, then confirm · Esc cancel"
        this.rotate.disabled=false;this.frame();return
      }
      const bytes=await readEquipmentAsset(descriptor)
      if(token!==this.generation||!same(ctx,this.context()))return
      const {GLTFLoader}=await import("three/addons/loaders/GLTFLoader.js")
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
  syncStrip(state){
    if(!this.strip)return
    const designs=this.getBlueprints?.()
    const ctx=this.context()
    const level=state.descriptor&&ctx?storey(claimRow(state.descriptor,ctx.world),ctx.pose):0
    const held=state.descriptor?.granite_held
    if(state.stripDesigns===designs&&state.stripLevel===level&&state.stripHeld===held)return
    state.stripLevel=level
    state.stripDesigns=designs
    state.stripHeld=held
    const choices=designs?.some(b=>b.id===state.blueprintId)?designs:[state.blueprint]
    this.strip.show(choices.map(b=>({...b,granite:graniteCost(b,level)})),state.blueprintId,held)
  }
  async startConstruction(blueprint,slot){
    this.cancel()
    const ctx=this.context()
    if(!ctx||!this.panel)return
    const token=this.generation
    const state={ctx,rotation:0,construction:true,blueprintId:blueprint.id,slot,checked:null,blueprint}
    this.onBlueprint?.(blueprint.id)
    if(this.hint)this.hint.textContent="Wheel or B selects · Z / C category · Shift + wheel rotates · Ctrl + wheel lifts · LMB / RT checks, then builds · Esc exits"
    this.syncStrip(state)
    this.active=state;this.panel.hidden=false
    if(this.mode)this.mode.hidden=false
    if(this.title)this.title.textContent=blueprint.name+" · construction projector"
    this.rotate.disabled=this.survey.disabled=true
    this.message("Checking the equipped projector and researched blueprint…")
    try{
      const descriptor=await request(ctx.channel,"construction_descriptor",{blueprint_id:blueprint.id,slot})
      if(token!==this.generation||!same(ctx,this.context()))return
      if(descriptor.blueprint?.id!==blueprint.id||descriptor.surface_revision!==ctx.id||
         descriptor.can_confirm!==false)throw Error("Construction context changed")
      const [w,h,d]=descriptor.collision.size_m
      if(JSON.stringify(descriptor.blueprint.size_m)!==JSON.stringify([w,h,d]))throw Error("Construction envelope changed")
      const claim=claimRow(descriptor,ctx.world)
      if(this.title&&claim){
        const side=2*gridRadius(claim)+1
        this.title.textContent=blueprint.name+" · "+side+" × "+side+" grid · "+(2*side)+" × "+(2*side)+" m"
      }
      const art=constructionPreviewModel(descriptor.blueprint)
      const group=new THREE.Group(),box=new THREE.BoxGeometry(w,h,d)
      const outline=new THREE.LineSegments(new THREE.EdgesGeometry(box),new THREE.LineBasicMaterial({color:0x41de99}))
      box.dispose();outline.position.y=h/2
      group.add(art.model,outline);ctx.interior.node.add(group)
      const grid=createConstructionGrid();ctx.interior.node.add(grid.root)
      Object.assign(state,{descriptor,group,grid,model:art.model,outline,material:art.material,lineMaterial:art.lineMaterial})
      this.rotate.disabled=false;this.frame()
    }catch(error){
      if(token===this.generation)this.message("Projection unavailable: "+(error?.message||String(error)))
    }
  }
  toggleDemolition(slot){
    if(this.active?.busy)return false
    if(this.active?.demolition){this.cancel();this.focus?.();return true}
    if(!["primary","secondary"].includes(slot)||!this.available())return false
    this.cancel()
    const ctx=this.context(),group=new THREE.Group()
    const geometry=new THREE.BoxGeometry(1,1,1)
    const mesh=new THREE.Mesh(geometry,new THREE.MeshBasicMaterial({
      color:0xff3d4b,transparent:true,opacity:.24,depthWrite:false
    }))
    mesh.add(new THREE.LineSegments(new THREE.EdgesGeometry(geometry),
      new THREE.LineBasicMaterial({color:0xff5967,transparent:true,opacity:.95})))
    group.add(mesh);group.visible=false;ctx.interior.node.add(group)
    this.active={ctx,group,slot,demolition:true,target:null,approved:false}
    this.panel.hidden=false
    this.title.textContent="Construction projector · Demolition"
    this.rotate.hidden=true
    this.survey.textContent="Check target"
    this.confirm.classList?.remove("border-emerald-500")
    this.confirm.classList?.add("border-rose-500","text-rose-200")
    if(this.mode){this.mode.hidden=false;this.mode.textContent="Exit demolition [X]"}
    if(this.hint)this.hint.textContent="Aim at a built piece · LMB / RT check · Second press demolishes · Esc cancel"
    this.frame();this.focus?.();return true
  }
  frameDemolition(s,ctx){
    const target=demolitionTarget(ctx.pose,ctx.world)
    if(s.removedWorld!==ctx.world){s.removedWorld=null;s.removedKey=null}
    const next=target?.key===s.removedKey?null:target
    if(s.key!==next?.key){
      s.key=next?.key;s.approved=false;s.checked=null;s.token=null
    }
    s.target=next
    s.group.visible=!!next
    if(next){
      const [a,b]=[next.min,next.max]
      s.group.position.set((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2)
      s.group.scale.set(b[0]-a[0]+.025,b[1]-a[1]+.025,b[2]-a[2]+.025)
    }
    this.survey.disabled=!next?.owned||!!s.busy
    this.confirm.hidden=!s.approved
    this.confirm.textContent="Demolish piece"
    this.confirm.disabled=!next?.owned||!s.approved||!!s.busy
    if(!s.busy){
      const name=next?.name||(next?.kind==="claim"?"Territorial Claim":"Granite foundation")
      this.message(s.checked||(!next?(s.lastReceipt||"Aim at a built piece within 4 m"):
        !next.owned?"This piece belongs to another pilot":name+" · Check target to demolish"))
    }
  }
  async checkDemolition(){
    const s=this.active,ctx=this.context()
    if(!s?.demolition||!s.target?.owned||s.busy||!same(s.ctx,ctx))return
    const key=s.key,payload=demolitionPayload(s.target,s.slot)
    s.busy=true;s.approved=false;s.token=null;this.message("Checking demolition…")
    try{
      const r=await request(ctx.channel,"construction_demolition_preview",payload)
      if(this.active!==s||s.key!==key)return
      if(r.claim_id!==payload.claim_id||r.kind!==payload.kind||!/^([a-f0-9]{64})$/.test(r.token))
        throw Error("Demolition target changed")
      s.token=r.token;s.approved=true
      s.checked="Recover "+r.quantity+" "+(r.item_id==="granite"?"granite":"Territorial Claim kit")+" · LMB / RT confirm demolition"
    }catch(error){
      if(this.active===s&&s.key===key)s.checked="Demolition blocked: "+String(error.message||error).replaceAll("_"," ")
    }finally{
      if(this.active===s){s.busy=false;this.frame();this.focus?.()}
    }
  }
  async demolish(){
    this.frame()
    const s=this.active,ctx=this.context()
    if(!s?.demolition||!s.approved||!s.token||!s.target?.owned||s.busy||!same(s.ctx,ctx))return
    const key=s.key,payload=demolitionPayload(s.target,s.slot)
    s.busy=true;this.message("Demolishing…")
    try{
      const r=await request(ctx.channel,"construction_demolish",{...payload,token:s.token})
      if(r.claim_id!==payload.claim_id||r.kind!==payload.kind)throw Error("Invalid demolition receipt")
      if(this.active===s){
        s.approved=false;s.token=null;s.checked=null;s.removedKey=key;s.removedWorld=ctx.world
        s.lastReceipt="Piece removed · recovered "+r.quantity+" "+(r.item_id==="granite"?"granite":"Territorial Claim kit")
      }
      this.onClaimPlaced?.();this.focus?.()
    }catch(error){
      if(this.active===s&&s.key===key){
        s.approved=false;s.token=null;s.checked="Demolition failed: "+String(error.message||error).replaceAll("_"," ")
      }
      // A lost response may have committed; refresh before allowing another check.
      this.onClaimPlaced?.()
    }finally{
      if(this.active===s){s.busy=false;this.frame()}
    }
  }
  frame(){
    const state=this.active
    if(!state)return
    const ctx=this.context()
    if(!same(state.ctx,ctx)){this.cancel();return}
    if(state.construction)this.syncStrip(state)
    if(!state.group)return
    if(state.demolition)return this.frameDemolition(state,ctx)
    const free=equipmentProposal(ctx.pose,state.rotation)
    const row=state.construction?claimRow(state.descriptor,ctx.world):null
    const level=storey(row,ctx.pose)
    const floorY=level?row.foundation.top_y+level*PITCH:undefined
    const roofY=row?.foundation&&state.descriptor.blueprint.socket==="roof"?(floorY??row.foundation.top_y)+2.4:null
    if(row&&this.title&&state.displayLevel!==level){
      const side=2*gridRadius(row)+1
      this.title.textContent=state.blueprint.name+" · "+side+" × "+side+" grid · "+(2*side)+" × "+(2*side)+" m · Storey "+(level+1)+"/"+STOREYS
      state.displayLevel=level
    }
    const proposed=state.construction?gridAim(ctx.pose,ctx.world,free,roofY,floorY):free
    const proposal=state.construction?snapClaimFoundation(state.descriptor,proposed,ctx.world):proposed
    if(level)proposal.level=level
    const cell=state.construction?gridCell(proposal,row):null
    if(state.blueprintId==="granite_foundation")proposal.lift=row?.foundation?0:(state.lift||0)
    if(state.grid)updateConstructionGrid(state.grid,row,ctx.world,level)
    state.foundationTarget=state.construction?claimFoundationTarget(state.descriptor,proposal,ctx.world):null
    const piece=state.construction&&state.blueprintId!=="granite_foundation"
    let blocked=""
    let pose=piece?piecePose(state.descriptor.blueprint,row,proposal,ctx.pose,ctx.world):
      equipmentPreviewPose(state.descriptor,proposal,ctx.pose,ctx.world,ctx.world.placementBounds||[],message=>{blocked=message})
    if(level&&state.blueprintId==="granite_foundation"){
      pose=null;state.foundationTarget=null
    }
    if(piece)state.foundationTarget=pose?{id:row.id,cell:pose.cell}:null
    const key=JSON.stringify(proposal)
    if(state.key!==key){state.key=key;state.checked=null;state.approved=false;state.rejected=false;state.requestKey=null}
    state.proposal=proposal
    const ground=ctx.world.ground(proposal.x,proposal.z)
    const blocks=pose?.foundation?.blocks||1
    const floor=Number.isFinite(ground)?ground:ctx.pose.y
    const base=state.blueprintId==="granite_foundation"?(row?.foundation?.top_y??(floor+.15+proposal.lift*.1))-2:floor
    state.group.scale.y=pose?.scale??blocks
    state.group.position.set(pose?.x??proposal.x,pose?.y??roofY??floorY??base,pose?.z??proposal.z)
    state.group.rotation.y=proposal.yaw
    if(state.claim){
      state.claimArea.root.rotation.y=-proposal.yaw
      if(!updateClaimAreaProjection(state.claimArea,ctx.world,proposal.x,state.group.position.y,proposal.z)){
        pose=null
        blocked ||= "Part of the plot has no supported ground · shift the claim"
      }
    }
    if(!pose){state.checked=null;state.approved=false;state.rejected=false}
    state.pose=pose
    const required=state.construction?blocks*graniteCost(state.descriptor.blueprint,level):0
    const enough=!state.construction||state.descriptor.granite_held>=required
    if(this.confirm){
      this.confirm.hidden=!state.claim&&!state.foundationTarget
      this.confirm.textContent=state.construction?"Build "+state.descriptor.blueprint.name:"Confirm claim"
      this.confirm.disabled=!state.approved||!pose||!enough||!!state.busy
    }
    this.rotate.textContent=piece?"Rotate 90°":"Rotate 15°"
    this.rotate.disabled=state.blueprintId==="granite_foundation"
    const tint=pose&&enough&&!state.rejected?0x41de99:0xef5350
    if(state.claim)colorClaimArea(state.claimArea,!!(pose&&enough&&!state.rejected))
    else state.outline.material.color.setHex(tint)
    if(state.construction){state.material.color.setHex(tint);state.lineMaterial.color.setHex(tint)}
    this.survey.disabled=!pose||!!state.busy
    if(!state.busy){
      const cost=state.construction?" · Granite "+state.descriptor.granite_held+"/"+required+
        (state.blueprintId==="granite_foundation"?(row?.foundation?" · "+blocks+" block"+(blocks===1?"":"s"):
        " · Ctrl + scroll · lift "+(.15+proposal.lift*.1).toFixed(2)+" m"):""):""
      const centre=gridRadius(row)+1
      const gridLabel=state.blueprintId==="granite_foundation"&&row?
        (cell?"Cell "+(cell.i+centre)+", "+(cell.j+centre)+" · ":""):""
      let reason=state.blueprintId==="granite_foundation"&&row?cellStatus(row,cell):""
      if(level&&state.blueprintId==="granite_foundation")reason="Use reinforced decks for upper floors"
      if(piece&&!pose)reason=!row?.foundation?"Build your centre foundation first":
        level===STOREYS-1&&["deck","flight"].includes(state.blueprint.shape)?"Eight-storey limit reached · finish with a roof":
        state.blueprint.shape==="flight"?"Leave a stairwell open · point the high end at a reinforced deck · keep a floor behind":
        state.blueprint.shape==="deck"?"Aim above a wall or post · leave the stairwell open":
        state.descriptor.blueprint.socket==="access"?"Aim at an empty cell · rotate the high end toward a raised foundation":
        state.descriptor.blueprint.socket==="roof"?"Aim above a wall or post, or between two supports":
        "Aim at a free position on a built cell · rotate or step back"
      if(!reason&&blocked)reason=blocked
      if(!reason&&!pose&&state.blueprintId==="granite_foundation"&&cell){
        const dx=Math.abs(ctx.pose.x-cell.x),dz=Math.abs(ctx.pose.z-cell.z)
        reason=Math.hypot(dx,dz)>4?"Move within 4 m of the selected cell":
          dx<=1.3&&dz<=1.3?"Step outside the selected cell":"Uneven or obstructed ground"
      }
      this.message(state.checked||(gridLabel+(pose?(enough?"Ready · check placement":"Insufficient granite"):
        reason||"Placement blocked"+(state.construction?" · move within reach and use supported, clear terrain":""))+cost))
    }
  }
  toolAction(){
    this.frame()
    if(this.active?.demolition)return this.active.approved?this.demolish():this.checkDemolition()
    // An approved claim still needs a separate, deliberate second press.
    if(this.active?.projectorClaim&&this.active.approved)return this.placeClaim()
    if(this.active?.construction&&this.active.foundationTarget&&this.active.approved)return this.placeFoundation()
    return this.check()
  }
  async placeClaim(){
    const s=this.active,ctx=this.context()
    if(!s?.claim||!s.approved||!s.pose||s.busy||!same(s.ctx,ctx))return
    const key=s.key,proposal={...s.proposal}
    s.requestKey??=crypto.randomUUID()
    s.busy=true;this.confirm.disabled=true;this.survey.disabled=true
    this.message("Commissioning territorial claim…")
    try{
      const row=await request(ctx.channel,"territorial_claim_place",{entry_id:s.entry,request_key:s.requestKey,...proposal})
      if(row.kind!=="territorial_claim"||!row.owned)throw Error("Invalid claim receipt")
      if(this.active===s)this.cancel()
      this.onClaimPlaced?.();this.focus?.()
    }catch(error){
      if(this.active===s&&s.key===key)s.checked="Claim not confirmed: "+(error?.message||String(error))+" · retry"
    }finally{
      if(this.active===s){s.busy=false;this.frame()}
    }
  }
  async placeFoundation(){
    this.frame()
    const s=this.active,ctx=this.context()
    if(!s?.construction||!s.foundationTarget||!s.approved||!s.pose||s.busy||!same(s.ctx,ctx))return
    const key=s.key,claim=s.foundationTarget.id,cell=s.foundationTarget.cell
    s.requestKey??=crypto.randomUUID()
    s.busy=true;this.confirm.disabled=true;this.survey.disabled=true
    const socket=s.pose.socket,level=s.proposal.level??0
    this.message("Building "+s.descriptor.blueprint.name+"…")
    try{
      const row=await request(ctx.channel,"construction_place",{blueprint_id:s.blueprintId,slot:s.slot,
        claim_id:claim,request_key:s.requestKey,...s.proposal})
      const installed=socket?row.pieces?.filter(p=>p.socket===socket&&(p.level??0)===level&&p.blueprint.id===s.blueprintId):claimSurfaces(row)
      if(row.id!==claim||!row.owned||!installed?.some(t=>t.i===cell.i&&t.j===cell.j))
        throw Error("Invalid construction receipt")
      const stillActive=this.active===s
      if(stillActive)this.cancel()
      this.onClaimPlaced?.();this.focus?.()
      // Keep building mode open; the refreshed authoritative descriptor and
      // equipment snapshot determine the next available cell and material count.
      if(stillActive)this.startConstruction(s.descriptor.blueprint,s.slot)
    }catch(error){
      if(this.active===s&&s.key===key)s.checked="Foundation not confirmed: "+(error?.message||String(error))+" · retry"
    }finally{
      if(this.active===s){s.busy=false;this.frame()}
    }
  }
  async check(){
    if(this.active?.demolition){this.frame();return this.checkDemolition()}
    const s=this.active,ctx=this.context()
    if(!s?.pose||s.busy||!same(s.ctx,ctx))return
    const key=s.key;s.busy=true;s.rejected=false;this.survey.disabled=true;this.message("Checking authoritative position…")
    try{
      const r=s.construction
        ?await request(ctx.channel,"construction_survey",{blueprint_id:s.blueprintId,slot:s.slot,...s.proposal})
        :await request(ctx.channel,"equipment_placement_preview",{entry_id:s.entry,...s.proposal})
      if(this.active!==s||s.key!==key)return
      if(s.construction){
        const expected=s.blueprintId==="granite_foundation"?"claim_foundation":"claim_piece"
        if(!s.pose||r.status!==expected||r.blueprint?.id!==s.blueprintId||r.surface_revision!==ctx.id||
          (r.can_confirm!==false&&!(s.foundationTarget&&r.status===expected&&r.claim_id===s.foundationTarget.id)))
          throw Error("Construction context changed")
        s.descriptor.granite_held=r.granite_held
        if(r.status==="claim_foundation"&&(r.granite_cost!==s.pose.foundation.blocks*r.blueprint.granite||
          Math.abs(r.pose.foundation.top_y-s.pose.foundation.top_y)>.005))throw Error("Foundation survey changed")
        if(expected==="claim_piece"&&(r.pose?.socket!==s.pose.socket||(r.pose.level??0)!==(s.proposal.level??0)||r.granite_cost!==graniteCost(r.blueprint,s.proposal.level??0)||
          Math.abs(r.pose.y-s.pose.y)>.005))throw Error("Piece survey changed")
        s.approved=r.can_confirm===true&&r.status===expected&&r.claim_id===s.foundationTarget?.id
        s.checked=s.approved?"Server survey passed · LMB / RT to build":
          "Server survey passed · granite "+r.granite_held+"/"+(r.granite_cost??r.blueprint.granite)+
          (s.foundationTarget?" · insufficient granite":" · building not enabled")
      }else if(s.claim){
        if(r.kind!=="territorial_claim"||r.surface_revision!==ctx.id||r.can_confirm!==true)
          throw Error("Territorial claim context changed")
        s.approved=true;s.checked="Server survey passed · "+(s.projectorClaim?"LMB / RT or Confirm claim":"Confirm claim")+" to claim this land"
      }else{
        if(r.model_sha256!==s.descriptor.model_sha256||r.manifest_sha256!==s.descriptor.manifest_sha256)
          throw Error("Equipment revision changed")
        s.checked="Server survey passed · confirmation not enabled"
      }
    }catch(error){
      if(this.active===s&&s.key===key){s.approved=false;s.rejected=true;s.checked="Server rejected: "+(error?.message||String(error))}
    }finally{
      if(this.active===s){s.busy=false;this.frame();this.focus?.()}
    }
  }
}
