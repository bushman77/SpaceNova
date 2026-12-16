import * as THREE from "three"
import {aimedMineral,sameDeposit} from "./surface_cutter.mjs"

export function nearestResource(nodes, pose, reach = 2) {
  if (!pose || !Number.isFinite(pose.x) || !Number.isFinite(pose.z)) return null
  let nearest = null, distance = reach
  for (const node of nodes) {
    const d = Math.hypot(node.x - pose.x, node.z - pose.z)
    if (d <= distance) {nearest = node; distance = d}
  }
  return nearest
}

const palette = {
  plant_fibre: 0x729f42, scrap_metal: 0xa27655, granite: 0x89939c, iron_ore: 0x9b5a42,
  polymer_scrap: 0x6b8f9e, branch: 0x87603c, copper_wire: 0xc67a37,
  salvaged_energy_cell: 0x39c5dd,
}

// Stable per-node variation: respawns/reconnects keep the same orientation.
export function resourceVisualSeed(id) {
  let seed = 2166136261
  for (const c of id) seed = Math.imul(seed ^ c.charCodeAt(0), 16777619)
  return (seed >>> 0) / 4294967296
}

function marker(node) {
  const group = new THREE.Group()
  group.position.set(node.x, node.y, node.z)
  group.rotation.y = resourceVisualSeed(node.id) * 2 * Math.PI
  const material = new THREE.MeshStandardMaterial({color: palette[node.item_id] ?? 0x9fb4ba, roughness: .8})
  for (let i = 0; i < 3; i++) {
    let geometry
    if (node.item_id === "plant_fibre") geometry = new THREE.ConeGeometry(.13, .52, 5)
    else if (node.method === "cut") geometry = new THREE.DodecahedronGeometry(.23, 0)
    else if (node.item_id === "branch") geometry = new THREE.CylinderGeometry(.04,.06,.48,6)
    else geometry = new THREE.BoxGeometry(.25,.17,.32)
    const mesh = new THREE.Mesh(geometry, material)
    const variation = resourceVisualSeed(node.id + ":" + i)
    const offset = resourceVisualSeed(node.id + ":offset:" + i)
    mesh.position.set((i-1)*.23 + (variation-.5)*.10,
      node.item_id === "plant_fibre" ? .26 : .16, (offset-.5)*.36)
    mesh.rotation.set(i*.35,variation*2*Math.PI,node.item_id === "branch" ? 1.4 : i*.16)
    group.add(mesh)
  }
  const ring = new THREE.Mesh(new THREE.TorusGeometry(.43,.025,6,24),
    new THREE.MeshBasicMaterial({color:0x71e4ef}))
  ring.rotation.x = -Math.PI/2
  ring.position.y = .045
  group.add(ring)
  const beacon = new THREE.Mesh(new THREE.OctahedronGeometry(.085),
    new THREE.MeshBasicMaterial({color:0x71e4ef}))
  beacon.position.y = .8
  group.add(beacon)
  return group
}
function dispose(group) {
  group.removeFromParent()
  const materials = new Set()
  group.traverse(obj => {
    obj.geometry?.dispose()
    if (obj.material) materials.add(obj.material)
  })
  for (const material of materials) material.dispose()
}
// Original placeholder industrial cutter, replaced by an AI3D model later.
function cutterEffect() {
  const group = new THREE.Group()
  const ray = new THREE.Mesh(new THREE.CylinderGeometry(.018,.018,1,8),
    new THREE.MeshBasicMaterial({color:0xffeb9c}))
  const glow = new THREE.Mesh(new THREE.CylinderGeometry(.045,.045,1,8),
    new THREE.MeshBasicMaterial({color:0xff7b25,transparent:true,opacity:.28,depthWrite:false}))
  const impact = new THREE.Mesh(new THREE.SphereGeometry(.10,8,6),
    new THREE.MeshBasicMaterial({color:0xffc363}))
  const body = new THREE.Mesh(new THREE.BoxGeometry(.14,.34,.13),
    new THREE.MeshStandardMaterial({color:0xe4a234,roughness:.65}))
  group.add(ray,glow,impact,body)
  return {group,ray,glow,impact,body}
}
function moveCutter(effect,pose,node,time) {
  const yaw=pose.yaw
  const start=new THREE.Vector3(pose.x+Math.sin(yaw)*.55+Math.cos(yaw)*.21,
    pose.y+1.20,pose.z-Math.cos(yaw)*.55+Math.sin(yaw)*.21)
  const end=new THREE.Vector3(node.x,node.y+.18,node.z)
  const delta=end.clone().sub(start), length=delta.length()
  if(length<.001)return
  const direction=delta.normalize()
  const rotation=new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0,1,0),direction)
  for(const beam of [effect.ray,effect.glow]){
    beam.position.copy(start).lerp(end,.5)
    beam.quaternion.copy(rotation)
    beam.scale.y=length
  }
  effect.body.position.copy(start).addScaledVector(direction,-.19)
  effect.body.quaternion.copy(rotation)
  effect.impact.position.copy(end)
  effect.impact.scale.setScalar(.8+.2*Math.sin(time*.04))
}
function same(a,b) {return a && b && a.id === b.id && a.channel === b.channel && a.interior === b.interior}
export class SurfaceGathering {
  constructor(root, onGather) {
    this.root = root
    this.onGather = onGather
    this.prompt = root.querySelector("#surface-gather-prompt")
    this.state = null
    this.activeSlot = "primary"
  }
  selectSlot(slot) {
    if(!["primary","secondary"].includes(slot))return false
    if(this.activeSlot!==slot){
      this.release()
      this.activeSlot=slot
      if(this.state){this.state.message="";this.state.nextPoll=0}
    }
    return true
  }
  refreshEquipment(){
    if(this.state){this.state.power=null;this.state.nextPoll=0}
  }
  clear() {
    if (this.state) {
      this.release()
      for (const object of this.state.objects.values()) dispose(object)
    }
    this.state = null
    if (this.prompt) this.prompt.style.display = "none"
  }
  sync(context, pose, interactive, time) {
    if (!context) {if(this.state) this.clear(); return}
    if (!same(this.state?.context,context)) {
      this.clear()
      this.state = {context, nodes:[], objects:new Map(), enabled:false, busy:false,
        polling:false, nextPoll:0, nearest:null, reach:2, cutReach:4, power:null,
        rechargeAvailable:false, cut:null, message:"", until:0}
    }
    const s = this.state
    if (!s.polling && !s.busy && !s.cut && time >= s.nextPoll) this.poll(s,time)
    const hand = interactive && s.enabled ? nearestResource(s.nodes.filter(n=>n.method!=="cut"),pose,s.reach) : null
    const mineral = interactive && s.enabled ? aimedMineral(s.nodes,pose,s.cutReach) : null
    s.nearest = mineral || hand
    if(s.cut){
      if(!interactive || !sameDeposit(s.cut.node,mineral)) this.release()
      else {
        moveCutter(s.cut.effect,pose,s.cut.node,time)
        if(!s.cut.pending && time>=s.cut.nextTick) this.cutTick(s,time)
      }
    }
    if (!this.prompt) return
    const message = interactive && s.message && time < s.until ? s.message : ""
    const active=s.power?.slots?.[this.activeSlot]
    const slotLabel=this.activeSlot==="primary"?"Primary":"Secondary"
    const held=s.enabled ? " · ["+(this.activeSlot==="primary"?"1":"2")+"] "+slotLabel+
      ": "+(active?.name||"Empty")+" · Switch 1/2" : ""
    const power = s.power?.charge_j == null ? "" : " · Pack "+Math.floor(100*s.power.charge_j/s.power.capacity_j)+"%"
    const recharge = s.rechargeAvailable && s.power?.charge_j != null &&
      s.power.charge_j < s.power.capacity_j ? " · [R] Recharge pack" : ""
    const label = !interactive ? "" : s.cut ? "Cutting "+s.cut.node.name+" · "+Math.floor(100*s.cut.progress)+"%"+power :
      message || ((s.nearest ? (s.busy ? "Gathering…" :
        s.nearest.method==="cut" ? "[Hold G] Cut "+s.nearest.name+" · "+s.nearest.quantity+
          (active?.ready ? "" : " · "+(active?.reason==="cutter_required"?"Equip cutter in "+slotLabel:
          String(active?.reason||"cutter required").replaceAll("_"," "))) :
        "[G] Gather "+s.nearest.name+" · "+s.nearest.quantity) :
      s.enabled && s.nodes.length ? "Aim at a mineral deposit or approach a hand-gathered resource" :
      s.enabled ? "No available resources nearby · explore suitable terrain" : "")+power+recharge+held)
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
        if(s.busy||s.cut||s.context.interior.disposed||!reply?.enabled||
           reply.surface_revision!==s.context.id||!Array.isArray(reply.nodes)||reply.nodes.length>64)return
        s.enabled=true
        s.reach=Number.isFinite(reply.reach)?Math.min(2,reply.reach):2
        s.cutReach=Number.isFinite(reply.cut_reach)?Math.min(4,reply.cut_reach):4
        s.power=reply.power??null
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
            const object=marker(node)
            s.objects.set(node.id,object)
            s.context.interior.node.add(object)
          }
        }
        s.nodes=nodes
      })
      .receive("error",()=>{if(this.state===s)s.polling=false})
      .receive("timeout",()=>{if(this.state===s)s.polling=false})
  }
  press() {
    const s=this.state
    if(!s?.nearest || s.busy || s.cut || !s.enabled)return false
    if(s.nearest.method!=="cut")return this.gather()
    const selected=s.power?.slots?.[this.activeSlot]
    if(!selected?.ready){
      this.message(s,selected?.reason==="cutter_required"?
        "Equip cutter in "+(this.activeSlot==="primary"?"Primary":"Secondary"):
        String(selected?.reason||"cutter required").replaceAll("_"," "))
      s.nextPoll=0
      return true
    }
    s.message=""
    const effect=cutterEffect()
    s.context.interior.node.add(effect.group)
    s.cut={node:s.nearest,slot:this.activeSlot,effect,progress:0,nextTick:0,pending:false}
    return true
  }
  release() {
    const s=this.state
    if(!s?.cut)return
    dispose(s.cut.effect.group)
    s.cut=null
    s.nextPoll=0
    if(s.context.channel.state==="joined")s.context.channel.push("cancel_surface_cut",{},5000)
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
          if(s.cut===cut){this.release();this.message(s,"Unexpected cutter reply")}
          return
        }
        if(reply.complete===true){
          if(s.cut===cut)this.release()
          const object=s.objects.get(node.id)
          if(object)dispose(object)
          s.objects.delete(node.id)
          s.nodes=s.nodes.filter(n=>n.id!==node.id)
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
        if(this.state===s&&s.cut===cut){this.release();this.message(s,"Cannot cut: "+String(reply?.reason||"unavailable").replaceAll("_"," "))}
      })
      .receive("timeout",()=>{
        if(this.state===s&&s.cut===cut){this.release();this.message(s,"Cut timed out · retry")}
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
