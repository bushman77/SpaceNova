import * as THREE from "three"
import {GLTFLoader} from "three/addons/loaders/GLTFLoader.js"
import {readEquipmentDigest,disposeEquipmentModel} from "./equipment_ghost.mjs"
import {validateEquipmentSnapshot,withEquipmentCollision} from "./equipment_snapshot_collision.mjs"

function request(channel){
  return new Promise((resolve,reject)=>channel.push("surface_equipment_snapshot",{},5000)
    .receive("ok",resolve).receive("error",r=>reject(Error(r?.reason||"Equipment snapshot unavailable")))
    .receive("timeout",()=>reject(Error("Equipment snapshot timed out"))))
}
function same(a,b){return a&&b&&a.id===b.id&&a.interior===b.interior&&a.channel===b.channel&&a.world===b.world}

// Entry/reconnect snapshot only. No mutation, polling or per-tick DB reads.
// Unique GLBs are decoded once and shared by static instances. A failed model
// blocks movement rather than introducing invisible solid obstacles.
export class SurfaceEquipmentInstances {
  constructor(){this.state=null}
  clear(){
    const s=this.state
    this.state=null
    if(!s)return
    s.group.removeFromParent()
    for(const model of s.models.values())disposeEquipmentModel(model)
    s.group.clear()
  }
  status(){return this.state?.status||""}
  sync(context){
    if(!context){this.clear();return null}
    if(!same(this.state?.context,context)){
      this.clear()
      const s={context,group:new THREE.Group(),models:new Map(),status:"Synchronizing surface equipment…",world:null}
      this.state=s
      this.load(s).catch(error=>{
        if(this.state!==s)return
        s.group.removeFromParent()
        for(const model of s.models.values())disposeEquipmentModel(model)
        s.models.clear();s.group.clear();s.world=null
        s.status="Equipment unavailable: "+(error?.message||String(error))+" · reconnect"
      })
    }
    return this.state.world
  }
  async load(s){
    const {context}=s
    const snapshot=validateEquipmentSnapshot(await request(context.channel),context.id)
    if(this.state!==s)return
    const loader=new GLTFLoader()
    let total=0
    for(const row of snapshot.instances){
      let model=s.models.get(row.model_sha256)
      if(!model){
        s.status="Loading placed equipment · "+s.models.size+" unique models"
        const bytes=await readEquipmentDigest(row.model_sha256)
        if(this.state!==s)return
        total+=bytes.byteLength
        if(total>128*1024*1024)throw Error("Equipment preview memory budget exceeded")
        const gltf=await loader.parseAsync(bytes,"")
        model=gltf.scene
        if(this.state!==s){disposeEquipmentModel(model);return}
        s.models.set(row.model_sha256,model)
        let unsupported=false
        model.traverse(o=>{if(o.isSkinnedMesh||o.isInstancedMesh)unsupported=true})
        if(unsupported||gltf.animations.length)throw Error("Placed equipment must be static")
      }
      const instance=model.clone(true)
      const root=new THREE.Group()
      root.add(instance);root.position.set(row.x,row.y,row.z);root.rotation.y=row.yaw
      root.updateMatrixWorld(true)
      const b=new THREE.Box3().setFromObject(root),e=.001
      if(b.isEmpty()||b.min.x<row.bounds.min_x-e||b.max.x>row.bounds.max_x+e||
        b.min.z<row.bounds.min_z-e||b.max.z>row.bounds.max_z+e||b.min.y<row.y-e||b.max.y>2+e)
        throw Error("Placed model exceeds persisted collision envelope")
      s.group.add(root)
    }
    if(this.state!==s)return
    if(context.interior.disposed)return this.clear()
    context.interior.node.add(s.group)
    s.world=withEquipmentCollision(context.world,snapshot)
    s.status=""
  }
}
