import {PITCH,STOREYS,storey} from "./storeys.mjs"
import * as THREE from "three"
import {aimedMineral,depositHit,sameDeposit,CutterTrigger,miningTransition,cutterBeamEnd} from "./surface_cutter.mjs"
import {createCutterView,updateCutterView} from "./surface_cutter_view.mjs"
import {createProjectorView,updateProjectorView} from "./surface_projector_view.mjs"
import {resourceColliders} from "./resource_collision.mjs"
import {isSalvage,createSalvageArt,createSalvageMesh} from "./surface_salvage_art.mjs"
import {createMiningArt,createMineralMesh,mineralImpact,createMiningBeam,updateMiningBeam,
  createMineralBreakup,updateMineralBreakup} from "./surface_mining_visuals.mjs"

export function nearestResource(nodes, pose, reach = 2) {
  if (!pose || !Number.isFinite(pose.x) || !Number.isFinite(pose.z)) return null
  let nearest = null, distance = reach
  for (const node of nodes) {
    const d = Math.hypot(node.x - pose.x, node.z - pose.z, (pose.y??node.y??0)-(node.y??pose.y??0))
    if (d <= distance) {nearest = node; distance = d}
  }
  return nearest
}

const palette = {
  plant_fibre: 0x729f42, granite: 0x89939c, iron_ore: 0x9b5a42, branch: 0x87603c,
}

// Stable per-node variation: respawns/reconnects keep the same orientation.
export function resourceVisualSeed(id) {
  let seed = 2166136261
  for (const c of id) seed = Math.imul(seed ^ c.charCodeAt(0), 16777619)
  return (seed >>> 0) / 4294967296
}

function marker(node,art,salvageArt) {
  const group = new THREE.Group()
  group.position.set(node.x, node.y, node.z)
  group.rotation.y = resourceVisualSeed(node.id) * 2 * Math.PI
  if(node.shape==="deposit"){
    const main=createMineralMesh(node,art)
    group.userData.mineralMesh=main
    group.add(main)
    return group
  }
  if(isSalvage(node.item_id)){
    group.add(createSalvageMesh(node,salvageArt))
    return group
  }
  const material = new THREE.MeshStandardMaterial({color: palette[node.item_id] ?? 0x9fb4ba, roughness: .8})
  for (let i = 0; i < 3; i++) {
    let geometry
    if (node.item_id === "plant_fibre") geometry = new THREE.ConeGeometry(.13, .52, 5)
    else if (node.shape === "loose_stone") geometry = new THREE.DodecahedronGeometry(.11, 0)
    else if (node.item_id === "branch") geometry = new THREE.CylinderGeometry(.04,.06,.48,6)
    else geometry = new THREE.BoxGeometry(.25,.17,.32)
    const mesh = new THREE.Mesh(geometry, material)
    const variation = resourceVisualSeed(node.id + ":" + i)
    const offset = resourceVisualSeed(node.id + ":offset:" + i)
    mesh.position.set((i-1)*(node.shape==="loose_stone" ? .12 : .23) + (variation-.5)*.10,
      node.item_id === "plant_fibre" ? .26 : node.shape==="loose_stone" ? .09 : .16, (offset-.5)*.36)
    mesh.rotation.set(i*.35,variation*2*Math.PI,node.item_id === "branch" ? 1.4 : i*.16)
    group.add(mesh)
  }
  return group
}
function dispose(group) {
  group.removeFromParent()
  const materials = new Set()
  group.traverse(obj => {
    if(!obj.isSprite)obj.geometry?.dispose()
    if(obj.isInstancedMesh)obj.dispose()
    if (obj.material) materials.add(obj.material)
  })
  for (const material of materials) material.dispose()
}
function same(a,b) {return a && b && a.id === b.id && a.channel === b.channel && a.interior === b.interior}
export class SurfaceGathering {
  constructor(root, onGather, onProject) {
    this.root = root
    this.onGather = onGather
    this.onProject = onProject
    this.prompt = root.querySelector("#surface-gather-prompt")
    this.state = null
    this.activeSlot = "primary"
    this.trigger = new CutterTrigger()
    this.gamepadDown = false
  }
  selectSlot(slot) {
    if(!["primary","secondary"].includes(slot))return false
    if(this.activeSlot!==slot){
      this.release()
      this.activeSlot=slot
      if(this.state){this.state.message="";this.state.nextPoll=0;this.state.autoClaimKey=null}
    }
    return true
  }
  claimBlueprint(s=this.state){
    const info=s?.claimInfo
    return info?.owned===false&&typeof info.entry_id==="string"&&info.entry_id.length
      ?{id:"territorial_claim",name:"Territorial Claim",kind:"territorial_claim",entry_id:info.entry_id}:null
  }
  currentBlueprint(s=this.state){
    if(s?.claimInfo?.owned===false)return this.claimBlueprint(s)
    return s?.blueprints?.find(b=>b.id===s.blueprintId)||s?.blueprints?.[0]||null
  }
  selectedProjector(s=this.state){
    const active=s?.power?.slots?.[this.activeSlot]
    return s?.enabled&&active?.item_id==="construction_projector"?active:null
  }
  projectorReady(s=this.state){
    return this.selectedProjector(s)?.projector_ready===true&&s?.power?.charge_j>0
  }
  missingBlueprint(s){
    return s?.claimInfo?.owned===false?"Craft a Territorial Claim kit in Crafting [I]":"Research Basic masonry in Technology [I]"
  }
  autoProjectClaim(s,interactive){
    const blueprint=this.claimBlueprint(s)
    if(!interactive||!blueprint||!this.projectorReady(s)||s.busy)return false
    const key=this.activeSlot+":"+blueprint.entry_id
    if(s.autoClaimKey===key)return false
    // Open once per selection/kit, not every frame after the user cancels.
    s.autoClaimKey=key
    if(this.onProject?.(blueprint,this.activeSlot)!==true){
      this.message(s,"Construction projection unavailable")
      return false
    }
    return true
  }
  cycleBlueprint(){
    const s=this.state
    if(!this.selectedProjector(s))return false
    if(s.claimInfo?.owned===false){
      this.message(s,this.claimBlueprint(s)?"Territorial Claim · [LMB / RT] Project":this.missingBlueprint(s))
      return true
    }
    if(!s.blueprints?.length){
      this.message(s,this.missingBlueprint(s))
      s.nextPoll=0;return true
    }
    const index=s.blueprints.findIndex(b=>b.id===this.currentBlueprint(s)?.id)
    const next=s.blueprints[(index+1)%s.blueprints.length]
    s.blueprintId=next.id;s.message=""
    return true
  }
  refreshEquipment(){
    this.release()
    if(this.state){this.state.power=null;this.state.nextPoll=0}
  }
  gamepadTrigger(held,interactive=true,onProjection=null){
    held=!!held
    if(held===this.gamepadDown)return
    this.gamepadDown=held
    if(held&&onProjection)onProjection()
    else if(held&&interactive)this.press("gamepad")
    else this.release("gamepad")
  }
  collidersFor(revision) {
    const s=this.state
    return s?.context.id===revision&&s.enabled?s.colliders:[]
  }
  clear() {
    this.release()
    if (this.state) {
      for (const object of this.state.objects.values()) dispose(object)
      if(this.state.cutterView)dispose(this.state.cutterView.root)
      if(this.state.projectorView)dispose(this.state.projectorView.root)
      for(const burst of this.state.bursts)dispose(burst.group)
      this.state.art?.dispose()
      this.state.salvageArt?.dispose()
    }
    this.state = null
    if (this.prompt) this.prompt.style.display = "none"
  }
  sync(context, pose, interactive, time, projecting=false) {
    if (!context) {if(this.state) this.clear(); return}
    if (!same(this.state?.context,context)) {
      this.clear()
      this.state = {context, nodes:[], colliders:[], objects:new Map(), enabled:false, busy:false,
        polling:false, nextPoll:0, nearest:null, reach:2, cutReach:4, power:null,
        rechargeAvailable:false, cut:null, cutterView:null, projectorView:null, blueprints:[], blueprintId:null, claimInfo:null, autoClaimKey:null, effect:null, art:null, salvageArt:null, bursts:[], nextCutAt:0, message:"", until:0}
    }
    const s = this.state
    s.bursts=s.bursts.filter(burst=>{
      if(updateMineralBreakup(burst,time))return true
      dispose(burst.group);return false
    })
    if (!s.polling && !s.busy && !s.cut && time >= s.nextPoll) this.poll(s,time)
    if(!projecting&&this.autoProjectClaim(s,interactive)){interactive=false;projecting=true}
    const hand = interactive && s.enabled ? nearestResource(s.nodes.filter(n=>n.method!=="cut"),pose,s.reach) : null
    const mineral = interactive && s.enabled ? aimedMineral(s.nodes,pose,s.cutReach) : null
    s.nearest = mineral || hand
    const active=s.power?.slots?.[this.activeSlot]
    const showCutter=interactive&&s.enabled&&active?.item_id==="basic_cutter"
    const showProjector=(interactive||projecting)&&!!this.selectedProjector(s)
    const hit=mineral?depositHit(mineral,pose,s.cutReach):null
    if(!showCutter||!active.ready)this.release()
    const firing=showCutter&&active.ready&&this.trigger.held
    const action=miningTransition(s.cut?.node,mineral,firing)
    if(action==="cancel"||action==="replace")this.stopCut(s,time)
    if(firing&&mineral&&!s.cut&&time>=s.nextCutAt){
      s.cut={node:mineral,slot:this.activeSlot,progress:0,nextTick:0,pending:false}
    }
    let emitter=null
    if(showCutter){
      if(!s.cutterView){
        s.cutterView=createCutterView()
        s.context.interior.node.add(s.cutterView.root)
      }
      emitter=updateCutterView(s.cutterView,pose,{ready:active.ready,
        charge:s.power?.capacity_j?s.power.charge_j/s.power.capacity_j:0,
        hit,firing,cutting:!!s.cut,progress:s.cut?.progress??0})
    }else if(s.cutterView)s.cutterView.root.visible=false
    if(showProjector){
      if(!s.projectorView){
        s.projectorView=createProjectorView()
        s.context.interior.node.add(s.projectorView.root)
      }
      updateProjectorView(s.projectorView,pose,{ready:this.projectorReady(s),
        charge:s.power?.capacity_j?s.power.charge_j/s.power.capacity_j:0,projecting})
    }else if(s.projectorView)s.projectorView.root.visible=false
    if(firing){
      if(!s.effect){
        s.art??=createMiningArt()
        s.effect=createMiningBeam(s.art)
        s.context.interior.node.add(s.effect.group)
      }
      const contact=hit?mineralImpact(s.context.interior.node,s.objects.get(mineral.id),pose,hit):null
      updateMiningBeam(s.effect,emitter,cutterBeamEnd(pose,contact,s.cutReach),!!hit,time,s.cut?.progress??0)
      if(s.cut&&!s.cut.pending&&time>=s.cut.nextTick)this.cutTick(s,time)
    }else if(s.effect){
      dispose(s.effect.group);s.effect=null
    }
    if (!this.prompt) return
    const plot=context.territories?.find(r=>r.owned&&r.foundation&&pose&&
      pose.x>=r.territory.min_x&&pose.x<=r.territory.max_x&&pose.z>=r.territory.min_z&&pose.z<=r.territory.max_z)
    const level=storey(plot,pose)
    const landed=plot&&Math.abs(pose.y-plot.foundation.top_y-level*PITCH)<.05
    if(landed&&level===STOREYS-1&&s.summit!==plot.id&&interactive&&
      plot.pieces?.some(p=>p.blueprint.shape==="deck"&&p.level===level-1&&
        Math.abs(p.x-pose.x)<=1&&Math.abs(p.z-pose.z)<=1)){
      s.summit=plot.id
      this.message(s,"Eighth storey reached · 17.92 m above your foundation")
      s.until=time+4500
    }
    const message = interactive && s.message && time < s.until ? s.message : ""
    const slotLabel=this.activeSlot==="primary"?"Primary":"Secondary"
    const held=s.enabled ? " · ["+(this.activeSlot==="primary"?"1":"2")+"] "+slotLabel+
      ": "+(active?.name||"Empty")+" · Switch 1/2" : ""
    const power = s.power?.charge_j == null ? "" : " · Pack "+Math.floor(100*s.power.charge_j/s.power.capacity_j)+"%"
    const recharge = s.rechargeAvailable && s.power?.charge_j != null &&
      s.power.charge_j < s.power.capacity_j ? " · [R] Recharge pack" : ""
    const blueprint=this.currentBlueprint(s)
    const projectorLabel=showProjector?(!blueprint?this.missingBlueprint(s):
      !this.projectorReady(s)?String(active?.projector_reason||"power pack required").replaceAll("_"," "):
      (landed?"Storey "+(level+1)+"/"+STOREYS+" · ":"")+blueprint.name+(blueprint.kind==="territorial_claim"?" · [LMB / RT] Project claim":" · [B] Cycle blueprint · [LMB / RT] Project · [X] Demolish")):null
    const label = !interactive ? "" : message || (projectorLabel?projectorLabel+power+recharge+held:
      s.cut ? "Cutting "+(s.cut.node.label||s.cut.node.name)+" · "+Math.floor(100*s.cut.progress)+"%"+power :
      firing ? "Cutter firing · Aim at a deposit"+power :
      ((s.nearest ? (s.busy ? "Gathering…" :
        s.nearest.method==="cut" ? "[Hold LMB / E / RT] Cut "+(s.nearest.label||s.nearest.name)+" · "+s.nearest.quantity+
          (active?.ready ? "" : " · "+(active?.reason==="cutter_required"?"Equip cutter in "+slotLabel:
          String(active?.reason||"cutter required").replaceAll("_"," "))) :
        "[E] Gather "+(s.nearest.label||s.nearest.name)+" · "+s.nearest.quantity) :
      s.enabled && s.nodes.length ? "Aim at a mineral deposit or approach a hand-gathered resource" :
      s.enabled ? "No available resources nearby · explore suitable terrain" : "")+
      (showCutter&&active.ready ? " · Hold LMB / RMB / RT to fire" : "")+power+recharge+held))
    if (this.prompt.textContent !== label) this.prompt.textContent = label
    this.prompt.style.display = label ? "block" : "none"
  }
  poll(s,time) {
    s.polling=true
    s.nextPoll=time+3000
    s.context.channel.push("surface_resources",{},5000)
      .receive("ok",reply=>{
        if(this.state!==s)return
        s.polling=false
        if(s.context.interior.disposed)return
        if(reply?.enabled===false){
          this.release()
          for(const object of s.objects.values())dispose(object)
          s.objects.clear();s.nodes=[];s.colliders=[];s.enabled=false;s.power=null;s.nearest=null;s.blueprints=[];s.blueprintId=null;s.claimInfo=null;s.autoClaimKey=null
          return
        }
        // The map installs its collider snapshot before returning this
        // reply, even if a gather/cut started while the poll was in flight.
        // Apply it before the next predicted movement frame.
        if(!reply?.enabled||reply.surface_revision!==s.context.id||
           !Array.isArray(reply.nodes)||reply.nodes.length>64)return
        s.enabled=true
        s.reach=Number.isFinite(reply.reach)?Math.min(2,reply.reach):2
        s.cutReach=Number.isFinite(reply.cut_reach)?Math.min(4,reply.cut_reach):4
        s.power=reply.power??null
        const claim=reply.territorial_claim
        s.claimInfo=typeof claim?.owned==="boolean"?{owned:claim.owned,entry_id:claim.entry_id}:null
        s.blueprints=Array.isArray(reply.construction_blueprints)?reply.construction_blueprints.filter(b=>b&&typeof b.id==="string"&&typeof b.name==="string").slice(0,32):[]
        if(!s.blueprints.some(b=>b.id===s.blueprintId))s.blueprintId=s.blueprints[0]?.id??null
        s.rechargeAvailable=reply.recharge_available===true
        const nodes=reply.nodes.filter(n=>n&&typeof n.id==="string"&&typeof n.name==="string"&&
          [n.x,n.y,n.z].every(Number.isFinite)&&Number.isInteger(n.quantity)&&n.quantity>0&&
          Number.isSafeInteger(n.generation)&&n.generation>=0)
        const incoming=new Map(nodes.map(n=>[n.id,n]))
        for(const [id,object] of s.objects){
          if(!incoming.has(id)){dispose(object);s.objects.delete(id)}
        }
        for(const node of nodes){
          if(!s.objects.has(node.id)){
            if(node.shape==="deposit")s.art??=createMiningArt()
            if(isSalvage(node.item_id))s.salvageArt??=createSalvageArt()
            const object=marker(node,s.art,s.salvageArt)
            s.objects.set(node.id,object)
            s.context.interior.node.add(object)
          }
        }
        s.nodes=nodes
        s.colliders=resourceColliders(nodes)
      })
      .receive("error",()=>{if(this.state===s)s.polling=false})
      .receive("timeout",()=>{if(this.state===s)s.polling=false})
  }
  // E / controller interact requires an actual nearby target; fire inputs remain independent.
  interact(source="keyboard") {
    const s=this.state
    if(!s?.enabled||!s.nearest||s.busy)return false
    if(s.nearest.method==="hand")return this.gather()
    return source==="keyboard"&&s.nearest.method==="cut" ? this.press(source) : false
  }
  press(source="keyboard") {
    if(this.trigger.sources.has(source))return true
    const s=this.state
    if(!s?.enabled||s.busy)return false
    if(source==="keyboard"&&s.nearest?.method==="hand")return this.gather()
    const selected=s.power?.slots?.[this.activeSlot]
    if(selected?.item_id==="construction_projector"){
      if(!["mouse-left","gamepad"].includes(source))return false
      const blueprint=this.currentBlueprint(s)
      if(!blueprint){this.message(s,this.missingBlueprint(s));return true}
      if(!this.projectorReady(s)){
        this.message(s,String(selected.projector_reason||"power pack required").replaceAll("_"," "))
        s.nextPoll=0;return true
      }
      if(this.onProject?.(blueprint,this.activeSlot)!==true)this.message(s,"Construction projection unavailable")
      return true
    }
    if(!selected?.ready){
      if(source==="keyboard"&&s.nearest?.method!=="cut"&&selected?.item_id!=="basic_cutter")return false
      this.message(s,selected?.reason==="cutter_required"?
        "Equip cutter in "+(this.activeSlot==="primary"?"Primary":"Secondary"):
        String(selected?.reason||"cutter not ready").replaceAll("_"," "))
      s.nextPoll=0
      return true
    }
    s.message=""
    this.trigger.hold(source)
    return true
  }
  stopCut(s,time=performance.now(),notify=true){
    if(!s?.cut)return
    s.cut=null
    s.nextCutAt=Math.max(s.nextCutAt,time+250)
    s.nextPoll=0
    if(notify&&s.context.channel.state==="joined")s.context.channel.push("cancel_surface_cut",{},5000)
  }
  release(source=null) {
    if(source===null)this.trigger.clear()
    else this.trigger.release(source)
    if(this.trigger.held)return
    const s=this.state
    if(!s)return
    this.stopCut(s)
    if(s.effect){dispose(s.effect.group);s.effect=null}
  }
  message(s,message) {
    if(this.state!==s)return
    s.message=message
    s.until=performance.now()+2500
  }
  cutTick(s,time) {
    const cut=s.cut,node=cut.node
    cut.pending=true
    cut.nextTick=time+500
    s.context.channel.push("cut_surface_resource",{node_id:node.id,generation:node.generation,slot:cut.slot},5000)
      .receive("ok",reply=>{
        if(this.state!==s)return
        if(reply?.node_id!==node.id||reply?.generation!==node.generation){
          if(s.cut===cut){this.stopCut(s);s.nextCutAt=performance.now()+750;this.message(s,"Unexpected cutter reply")}
          return
        }
        if(reply.complete===true){
          if(s.cut===cut)this.stopCut(s,performance.now(),false)
          if(reply.power)s.power=reply.power
          else if(s.power?.charge_j!=null&&!reply.already_collected){
            const charge=Math.max(0,s.power.charge_j-(s.power.cost_j||6000))
            const slots=Object.fromEntries(Object.entries(s.power.slots).map(([slot,status])=>
              [slot,status.ready&&charge<(s.power.cost_j||6000)?{...status,ready:false,reason:"power_pack_depleted"}:status]))
            s.power={...s.power,charge_j:charge,slots}
          }
          if(s.nodes.some(n=>sameDeposit(n,node))){
            const object=s.objects.get(node.id)
            if(object){
              if(!reply.already_collected){
                s.art??=createMiningArt()
                if(s.bursts.length>=3)dispose(s.bursts.shift().group)
                const burst=createMineralBreakup(node,s.art,performance.now())
                s.bursts.push(burst);s.context.interior.node.add(burst.group)
              }
              dispose(object)
            }
            s.objects.delete(node.id)
            s.nodes=s.nodes.filter(n=>!sameDeposit(n,node))
            s.colliders=resourceColliders(s.nodes)
          }
          s.nearest=null
          s.nextPoll=0
          this.message(s,reply.already_collected?"Resource already collected":"+"+reply.quantity+" "+reply.name+" · Backpack [I]")
          this.onGather?.()
          return
        }
        if(s.cut!==cut)return
        cut.pending=false
        cut.progress=Math.max(0,Math.min(1,Number(reply.progress)||0))
      })
      .receive("error",reply=>{
        if(this.state===s&&s.cut===cut){
          this.stopCut(s)
          s.nextCutAt=performance.now()+750
          const reason=String(reply?.reason||"unavailable")
          if(["cutter_required","cutter_changed","power_pack_required","power_pack_changed","power_pack_depleted"].includes(reason)){
            this.release();s.nextPoll=0
          }
          this.message(s,"Cannot cut: "+reason.replaceAll("_"," "))
        }
      })
      .receive("timeout",()=>{
        if(this.state===s&&s.cut===cut){this.stopCut(s);s.nextCutAt=performance.now()+750;this.message(s,"Cut timed out · retry")}
      })
  }
  recharge() {
    const s=this.state
    if(!s?.enabled||!s.rechargeAvailable||s.busy||s.cut||s.power?.charge_j==null||
      s.power.charge_j>=s.power.capacity_j)return false
    s.busy=true
    const finish=message=>{
      if(this.state!==s)return
      s.busy=false;s.nextPoll=0;this.message(s,message)
    }
    s.context.channel.push("recharge_surface_pack",{},5000)
      .receive("ok",reply=>{
        if(this.state!==s)return
        if(s.power)s.power={...s.power,charge_j:reply.charge_j,capacity_j:reply.capacity_j}
        finish("Power pack recharged")
        this.onGather?.()
      })
      .receive("error",reply=>finish("Cannot recharge: "+String(reply?.reason||"unavailable").replaceAll("_"," ")))
      .receive("timeout",()=>finish("Recharge timed out · retry"))
    return true
  }
  gather() {
    const s = this.state
    if (!s?.nearest || s.nearest.method === "cut" || s.busy || s.polling || !s.enabled) return false
    const node = s.nearest
    s.busy = true
    const finish = message => {
      if (this.state !== s) return
      s.busy = false
      s.message = message
      s.until = performance.now()+2500
    }
    s.context.channel.push("gather_surface_resource",{node_id:node.id,generation:node.generation},5000)
      .receive("ok",reply => {
        if (this.state !== s) return
        if (reply?.node_id !== node.id || reply?.generation !== node.generation) {finish("Unexpected resource reply · retry"); return}
        const object = s.objects.get(node.id)
        if (object) dispose(object)
        s.objects.delete(node.id)
        s.nodes = s.nodes.filter(n => n.id !== node.id)
        s.colliders=resourceColliders(s.nodes)
        s.nearest = null
        s.nextPoll=0
        finish(reply.already_collected ? "Resource already collected" : "+"+reply.quantity+" "+reply.name+" · Backpack [I]")
        this.onGather?.()
      })
      .receive("error",reply=>finish("Cannot gather: "+String(reply?.reason||"unavailable").replaceAll("_"," ")))
      .receive("timeout",()=>finish("Gather timed out · retry"))
    return true
  }
}
