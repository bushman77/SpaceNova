import {doorSample,doorFraction} from "./ai3d_door_interpolation.mjs"
import {parseGatewayCameraCollision} from "./ai3d_camera_collision.mjs"
// Local gameplay art, enabled only by the matching authoritative server layout.
const prefix = /^sol:surface:earth:(ai3d|ai3dwalk|ai3dauto)_([0-9a-f]{16}):(terminal|freight|inspection|power|habitation|research)$/

export function gatewayContract(boxes) {
  const walls=boxes.filter(b=>b.kind==="wall")
  if(walls.length!==6)return null
  let digest=null, walkable=null, mode=null
  const bounds={}
  for(const wall of walls){
    const match=prefix.exec(wall.facility_id||"")
    if(!match || (digest && digest!==match[2]) ||
      (mode!==null && mode!==match[1]) ||
      Object.hasOwn(bounds,match[3]))return null
    digest=match[2]
    mode=match[1]
    walkable=mode!=="ai3d"
    bounds[match[3]]=[wall.x-wall.width_m/2,-wall.z-wall.depth_m/2,
      wall.x+wall.width_m/2,-wall.z+wall.depth_m/2]
  }
  return {digest,bounds,walkable,automatic:mode==="ai3dauto"}
}

export function matchesGateway(manifest,contract){
  if(manifest?.digest!==contract.digest || manifest.buildings?.length!==6)return false
  const seen=new Set()
  return manifest.buildings.every(b=>{
    if(seen.has(b.id))return false
    seen.add(b.id)
    const expected=contract.bounds[b.id]
    return expected && Array.isArray(b.bounds_xy) && b.bounds_xy.length===4 &&
      b.bounds_xy.every((v,i)=>Number.isFinite(v)&&Math.abs(v-expected[i])<1e-6)
  })
}

// Match the baked open-pose collision. Sample each clip's final translation
// directly; no continuously running mixer or proximity state is required.
export function holdDoorsOpen(T,gltf){
  sampleDoors(T,gltf,1)
}

export function sampleDoors(T,gltf,fraction){
  const clips=gltf.animations.filter(clip=>clip.name.endsWith("_open"))
  if(!clips.length)throw Error("Walkable building has no door clips")
  for(const clip of clips){
    for(const track of clip.tracks){
      const binding=T.PropertyBinding.parseTrackName(track.name)
      if(binding.propertyName!=="position")continue
      const node=T.PropertyBinding.findNode(gltf.scene,binding.nodeName)
      if(!node)throw Error("Missing animated door "+binding.nodeName)
      const last=track.createInterpolant().evaluate(clip.duration*fraction)
      node.position.fromArray(last)
    }
  }
  gltf.scene.updateMatrixWorld(true)
}

function disposeRoots(roots){
  const resources=new Set()
  for(const root of roots)root.traverse(node=>{
    if(node.geometry)resources.add(node.geometry)
    for(const m of Array.isArray(node.material)?node.material:[node.material]){
      if(!m)continue
      resources.add(m)
      for(const v of Object.values(m))if(v?.isTexture)resources.add(v)
    }
  })
  for(const r of resources)r.dispose()
}

export function createGatewayArt(interior, parent, ground, onReady){
  const T=interior.THREE
  let disposed=false, generation=0, active=null, key=null
  let models=new Map(), doorRows=[]
  function clear(){
    if(active){parent.remove(active);disposeRoots([active]);active=null}
    models.clear()
    interior.ai3dGatewayActive=false
    interior.ai3dCameraRects=null
    onReady(false)
  }
  async function apply(contract){
    const next=contract ? contract.digest+":"+contract.walkable+":"+contract.automatic : null
    if(next===key)return
    key=next
    const token=++generation
    clear()
    if(!contract || typeof document==="undefined" ||
      document.querySelector("#game-client")?.dataset.nativeClient!=="true" ||
      typeof interior.loadGltf!=="function")return
    const root=new T.Group()
    root.name="AI3D / Continental Gateway"
    root.position.y=ground
    try{
      const base=new URL("./settlement-assets/",document.baseURI)
      const response=await fetch(new URL("manifest.json",base))
      if(!response.ok)throw Error("AI3D pack not staged in native client")
      const manifest=await response.json()
      if(!matchesGateway(manifest,contract))throw Error("AI3D client and server layouts differ")
      let cameraRects=null
      if(contract.walkable){
        try{
          const collision=await fetch(new URL("camera-collision.tsv",base))
          if(collision.ok)cameraRects=parseGatewayCameraCollision(await collision.text(),contract)
          if(!cameraRects)console.warn("SpaceNova: no matching local AI3D camera collision; using conservative footprint guard")
        }catch(error){
          console.warn("SpaceNova: camera collision load failed",error)
        }
      }
      const load=async file=>{
        if(!/^[a-z0-9_]+\.glb$/.test(file))throw Error("Invalid AI3D model name")
        const gltf=await interior.loadGltf(new URL(file,base).href)
        if(!gltf?.scene)throw Error("Missing GLB scene")
        return gltf
      }
      const loadedModels=new Map()
      root.add((await load(manifest.infrastructure)).scene)
      for(const b of manifest.buildings){
        if(disposed||token!==generation)throw Error("Cancelled")
        const holder=new T.Group()
        const [x,y,z]=b.position
        holder.position.set(x,z,-y)
        holder.rotation.y=T.MathUtils.degToRad(b.yaw_deg)
        const gltf=await load(manifest.assets[b.building].file)
        holder.add(gltf.scene)
        if(contract.automatic) {
          sampleDoors(T,gltf,0)
          loadedModels.set(b.id,{gltf,fraction:0,sample:null})
        } else if(contract.walkable) holdDoorsOpen(T,gltf)
        root.add(holder)
      }
      if(disposed||token!==generation)throw Error("Cancelled")
      parent.add(root)
      active=root
      models=loadedModels
      updateDoors(doorRows)
      animateDoors(performance.now())
      interior.ai3dCameraRects=cameraRects
      interior.ai3dGatewayActive=true
      onReady(true)
      console.info("SpaceNova: loaded matching AI3D Continental Gateway",contract.digest)
    }catch(error){
      disposeRoots([root])
      if(!disposed&&token===generation)console.warn("SpaceNova AI3D gateway art unavailable:",error)
    }
  }
  function updateDoors(rows){
    doorRows=rows
    const now=performance.now()
    for(const row of rows){
      const id=row.facility_id.split(":").at(-1)
      const model=models.get(id)
      if(model)model.sample=doorSample(model.sample,row.door_fraction,now)
    }
    // Collision continues to use the latest authoritative fraction, not the
    // delayed visual interpolation.
    interior.ai3dDoorGates=rows.filter(row=>row.door_fraction<1).map(row=>[
      row.x-row.width_m/2,row.z-row.depth_m/2,row.x+row.width_m/2,row.z+row.depth_m/2])
  }
  function animateDoors(now){
    for(const model of models.values()){
      if(!model.sample)continue
      const fraction=doorFraction(model.sample,now)
      if(Math.abs(model.fraction-fraction)<1e-7)continue
      sampleDoors(T,model.gltf,fraction)
      model.fraction=fraction
    }
  }
  return {apply,updateDoors,animateDoors,dispose(){disposed=true;++generation;clear()}}
}
