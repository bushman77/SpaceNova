import {loadEqgScene} from "./eqg_scene.mjs"
import {retainCompiledSurface} from "./compiled_surface_state.mjs"

// The local development asset is staged from the same candidate revision as
// the server. Only the server's announced SHA-256 can authorize this scene.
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
    const response=await fetch("/zone-assets/continental_gateway.eqg",{signal:controller.signal})
    if(!response.ok)throw Error("local EQG asset missing; start client with SPACENOVA_EQG_DEV=1")
    const bytes=await response.arrayBuffer()
    if(bytes.byteLength>256*1024*1024)throw Error("EQG size exceeds limit")
    if(!globalThis.crypto?.subtle)throw Error("SHA-256 unavailable in this webview")
    const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),b=>b.toString(16).padStart(2,"0")).join("")
    if(id!=="eqg:"+hash)throw Error("server/client archive digest mismatch")
    const scene=await loadEqgScene(bytes,"continental_gateway")
    if(interior.disposed||controller.signal.aborted){scene.dispose();return}
    loaded=scene;group.add(scene.group);release=retainCompiledSurface(id)
    interior.compiledStatus="Compiled EQG verified"
  }
  run().catch(error=>{
    if(controller.signal.aborted)return
    interior.compiledStatus="EQG load failed: "+error.message
    console.error(interior.compiledStatus)
  })
}
