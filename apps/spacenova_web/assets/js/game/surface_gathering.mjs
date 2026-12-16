import * as THREE from "three"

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
  plant_fibre: 0x729f42, scrap_metal: 0xa27655, granite: 0x89939c,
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
    else if (node.item_id === "granite") geometry = new THREE.DodecahedronGeometry(.23, 0)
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
function same(a,b) {return a && b && a.id === b.id && a.channel === b.channel && a.interior === b.interior}
export class SurfaceGathering {
  constructor(root, onGather) {
    this.root = root
    this.onGather = onGather
    this.prompt = root.querySelector("#surface-gather-prompt")
    this.state = null
  }
  clear() {
    if (this.state) for (const object of this.state.objects.values()) dispose(object)
    this.state = null
    if (this.prompt) this.prompt.style.display = "none"
  }
  sync(context, pose, interactive, time) {
    if (!context) {if(this.state) this.clear(); return}
    if (!same(this.state?.context,context)) {
      this.clear()
      this.state = {context, nodes:[], objects:new Map(), enabled:false, busy:false,
        polling:false, nextPoll:0, nearest:null, reach:2, message:"", until:0}
    }
    const s = this.state
    if (!s.polling && !s.busy && time >= s.nextPoll) this.poll(s,time)
    s.nearest = interactive && s.enabled ? nearestResource(s.nodes,pose,s.reach) : null
    if (!this.prompt) return
    const message = interactive && s.message && time < s.until ? s.message : ""
    const label = message || (s.nearest ? (s.busy ? "Gathering…" : "[G] Gather "+s.nearest.name+" · "+s.nearest.quantity) :
      interactive && s.enabled && s.nodes.length ? "Find a cyan-marked resource node · G to gather" :
      interactive && s.enabled ? "No available resources nearby · explore suitable terrain" : "")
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
        if(s.busy||s.context.interior.disposed||!reply?.enabled||
           reply.surface_revision!==s.context.id||!Array.isArray(reply.nodes)||reply.nodes.length>64)return
        s.enabled=true
        s.reach=Number.isFinite(reply.reach)?Math.min(2,reply.reach):2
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
  gather() {
    const s = this.state
    if (!s?.nearest || s.busy || s.polling || !s.enabled) return false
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
