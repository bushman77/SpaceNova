import {openGatewayBuildings} from "./gateway_buildings.mjs"
import {createEqgScene} from "./eqg_scene.mjs"
import {unzlibSync} from "three/addons/libs/fflate.module.js"
import {readStaticEqg} from "./eqg_archive.mjs"
import {createLocalCollision} from "./compiled_local_collision.mjs"
import {withGatewayTreeCollision,gatewayClearing} from "./eqg_tree_collision.mjs"
import {retainCompiledSurface} from "./compiled_surface_state.mjs"

import {readInstalledWorld,worldAssetError} from "./world_assets.mjs"

const nextPaint=()=>new Promise(resolve=>setTimeout(resolve,0))

// The verified PFS archive consists of many independent zlib blocks (at most
// 16 KiB compressed / 8 KiB expanded each). Use Three's bundled decoder rather
// than constructing a WebKit DecompressionStream for every tiny block.
export function inflateCompiledBlock(bytes,size){
  if(bytes.length>16384||size<=0||size>8192)throw Error("Invalid EQG block bounds")
  const decoded=unzlibSync(bytes)
  if(decoded.length!==size)throw Error("EQG inflated block length mismatch")
  return decoded
}

export function buildCompiledSurface(interior,id){
  const T=interior.THREE,group=new T.Group()
  group.name="SpaceNova / compiled surface"
  interior.node=group;interior.scene.add(group)
  interior.ai3dGatewayActive=true
  interior.compiledSurfaceId=id
  const ambient=new T.HemisphereLight(0xc5ddff,0x635c42,2.0)
  const sun=new T.DirectionalLight(0xfff4da,2.0);sun.position.set(-500,1000,600)
  for(const light of [ambient,sun]){interior.scene.add(light);interior.lights.push(light)}
  const controller=new AbortController()
  let loaded=null,release=null
  interior.disposeSurface=()=>{controller.abort();release?.();loaded?.dispose()}
  interior.compiledStatus="Loading compiled EQG…"
  async function run(){
    const status=message=>{if(!controller.signal.aborted)interior.compiledStatus=message}
    status("Reading the local map…")
    const bytes=await readInstalledWorld(id)
    if(controller.signal.aborted)return
    status("Verifying map data…");await nextPaint()
    if(!globalThis.crypto?.subtle)throw Error("SHA-256 unavailable in this webview")
    const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),b=>b.toString(16).padStart(2,"0")).join("")
    if(id!=="eqg:"+hash)throw Error("server/client archive digest mismatch")
    status("Unpacking terrain · 0%");await nextPaint()
    const decoded=await readStaticEqg(bytes,"continental_gateway",{inflate:inflateCompiledBlock,onProgress:async(done,total)=>{
      if(controller.signal.aborted)throw Error("EQG loading cancelled")
      status("Unpacking terrain · "+Math.floor(100*done/total)+"%")
      await nextPaint()
    }})
    status("Preparing terrain and buildings…");await nextPaint()
    openGatewayBuildings(decoded,hash)
    const collisionMesh=withGatewayTreeCollision(decoded,hash)
    const collision=createLocalCollision(collisionMesh.mesh)
    if(collisionMesh.treeCount)console.info("Gateway trunk collision:",collisionMesh.treeCount,"trees")
    status("Loading world textures…");await nextPaint()
    const scene=await createEqgScene(decoded,{onProgress:(done,total)=>status("Loading world textures · "+done+"/"+total)})
    if(interior.disposed||controller.signal.aborted){scene.dispose();return}
    collision.setClearing=gatewayClearing(collisionMesh.trees,scene.mesh.geometry.index)
    loaded=scene;group.add(scene.group);interior.localCollision=collision;release=retainCompiledSurface(id)
    interior.compiledStatus="Compiled EQG verified"
  }
  run().catch(error=>{
    if(controller.signal.aborted)return
    interior.compiledError="The local map could not load. "+worldAssetError(error)
    interior.compiledStatus="Local EQG unavailable: "+worldAssetError(error)+" · return to launcher"
    console.error(interior.compiledStatus)
  })
}
