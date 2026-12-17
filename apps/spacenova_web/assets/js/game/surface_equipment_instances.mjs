import {CLAIM_HEIGHT} from "./storeys.mjs"
import * as THREE from "three"
import {readEquipmentDigest,disposeEquipmentModel} from "./equipment_ghost.mjs"
import {validateEquipmentSnapshot,withEquipmentCollision} from "./equipment_snapshot_collision.mjs"
import {claimConsole,consoleFooting,claimHologram} from "./territorial_claim.mjs"
import {graniteMaterial,mapGranite} from "./granite_material.mjs"
import {graniteModel} from "./granite_pieces.mjs"
import {claimSurfaces} from "./construction_grid.mjs"

function request(channel){
  return new Promise((resolve,reject)=>channel.push("surface_equipment_snapshot",{},5000)
    .receive("ok",resolve).receive("error",r=>reject(Error(r?.reason||"Equipment snapshot unavailable")))
    .receive("timeout",()=>reject(Error("Equipment snapshot timed out"))))
}
function same(a,b){return a&&b&&a.id===b.id&&a.interior===b.interior&&a.channel===b.channel&&a.world===b.world}
function dispose(group,models){
  // Dispose shared materials once, including templates that failed validation.
  for(const model of models.values())if(!model.parent)group.add(model)
  disposeEquipmentModel(group)
  group.clear()
  models.clear()
}

// Poll the authoritative snapshot only every few seconds. Keep the same
// movement world object when nothing changed; only complete new snapshots
// replace the old meshes and colliders together.
export class SurfaceEquipmentInstances {
  constructor(){this.state=null}
  clear(){
    const s=this.state;this.state=null
    if(s)dispose(s.group,s.models)
  }
  status(){return this.state?.status||""}
  refresh(){
    if(this.state){this.state.next=0;this.poll(this.state)}
  }
  sync(context,showClaims=false){
    if(!context){this.clear();return null}
    if(!same(this.state?.context,context)){
      this.clear()
      this.state={context,group:new THREE.Group(),models:new Map(),status:"Synchronizing surface equipment…",
        world:null,next:0,busy:false,key:null}
    }
    this.state.showClaims=showClaims
    if(this.state.boundaries)this.state.boundaries.visible=showClaims
    this.poll(this.state)
    return this.state.world
  }
  poll(s){
    if(s.busy||performance.now()<s.next)return
    s.busy=true;s.next=performance.now()+3000
    this.load(s).catch(error=>{
      if(this.state!==s)return
      s.world=null;s.key=null
      s.status="Equipment unavailable: "+(error?.message||String(error))+" · retrying"
    }).finally(()=>{s.busy=false})
  }
  async load(s){
    const {context}=s
    const snapshot=validateEquipmentSnapshot(await request(context.channel),context.id)
    if(this.state!==s)return
    const key=JSON.stringify([snapshot.instances,snapshot.recovering,snapshot.territory_protected_bounds,snapshot.protected_bounds])
    if(key===s.key&&s.world){s.status="";return}
    const group=new THREE.Group(),models=new Map()
    const boundaries=new THREE.Group()
    group.add(boundaries)
    let loader
    let total=0,installed=false,stone
    try{
      for(const row of snapshot.instances){
        let model
        if(row.kind==="territorial_claim"){
          model=claimConsole();models.set("claim:"+row.id,model)
        }else{
          model=models.get(row.model_sha256)
          if(!model){
            const bytes=await readEquipmentDigest(row.model_sha256)
            if(this.state!==s)return
            total+=bytes.byteLength
            if(total>128*1024*1024)throw Error("Equipment preview memory budget exceeded")
            if(!loader){
              const {GLTFLoader}=await import("three/addons/loaders/GLTFLoader.js")
              loader=new GLTFLoader()
            }
            const gltf=await loader.parseAsync(bytes,"")
            model=gltf.scene;models.set(row.model_sha256,model)
            if(this.state!==s)return
            let unsupported=false
            model.traverse(o=>{if(o.isSkinnedMesh||o.isInstancedMesh)unsupported=true})
            if(unsupported||gltf.animations.length)throw Error("Placed equipment must be static")
          }
        }
        const root=new THREE.Group()
        const consoleY=row.kind==="territorial_claim"&&row.foundation?row.foundation.top_y:row.y
        root.add(model.clone(true));root.position.set(row.x,consoleY,row.z);root.rotation.y=row.yaw
        root.updateMatrixWorld(true)
        const b=new THREE.Box3().setFromObject(root),e=.001
        if(b.isEmpty()||b.min.x<row.bounds.min_x-e||b.max.x>row.bounds.max_x+e||
          b.min.z<row.bounds.min_z-e||b.max.z>row.bounds.max_z+e||b.min.y<consoleY-e||
          b.max.y>(row.kind==="territorial_claim"?consoleY+row.height_m:2)+e)
          throw Error("Placed model exceeds persisted collision envelope")
        group.add(root)
        if(row.kind==="territorial_claim"){
          if(!row.foundation){
            const skirt=consoleFooting()
            root.add(skirt);models.set("footing:"+row.id,skirt)
          }
          for(const p of row.pieces||[]){
            const {model}=graniteModel(p.blueprint,false,p.open,stone??=graniteMaterial())
            model.position.set(p.x,p.y,p.z);model.rotation.y=p.yaw
            model.scale.y=p.height/p.blueprint.size_m[1]
            group.add(model);models.set([row.id,p.i,p.j,p.socket,p.level??0].join(":"),model)
          }
          for(const f of claimSurfaces(row)){
            for(let layer=0;layer<f.thickness_m/2;layer++){
              const geometry=mapGranite(new THREE.BoxGeometry(2,2,2),0,1-layer*2,0)
              const slab=new THREE.Mesh(geometry,stone??=graniteMaterial())
              slab.position.set(row.x+f.i*2,f.top_y-1-layer*2,row.z+f.j*2)
              group.add(slab);models.set("foundation:"+row.id+":"+f.i+":"+f.j+":"+layer,slab)
            }
          }
        }
        if(row.kind==="territorial_claim"&&row.owned){
          const volume=claimHologram(row);volume.material.opacity=.28
          volume.position.set(row.x,consoleY+CLAIM_HEIGHT/2,row.z)
          boundaries.add(volume);models.set("boundary:"+row.id,volume)
        }
      }
      if(this.state!==s||context.interior.disposed)return
      dispose(s.group,s.models)
      boundaries.visible=s.showClaims
      s.boundaries=boundaries
      context.interior.node.add(group)
      const areas=snapshot.instances.filter(row=>row.kind==="territorial_claim")
        .flatMap(row=>[row.bounds,...claimSurfaces(row).map(t=>t.bounds),...(row.pieces||[]).filter(p=>p.socket==="access").map(p=>p.bounds)])
      context.world.setClearing?.([...areas,...(snapshot.recovering||[])])
      s.group=group;s.models=models;s.world=withEquipmentCollision(context.world,snapshot)
      s.key=key;s.status="";installed=true
    }finally{
      if(!installed)dispose(group,models)
    }
  }
}
