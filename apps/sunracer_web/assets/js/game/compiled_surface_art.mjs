import {createEqgScene} from "./eqg_scene.mjs"
import {readStaticEqg} from "./eqg_archive.mjs"
import {createLocalCollision} from "./compiled_local_collision.mjs"
import {retainCompiledSurface} from "./compiled_surface_state.mjs"

// Resolve the asset against the authenticated session's configured server.
// Only loopback development may use the original staged local archive.
export function compiledArchiveUrl(id, serverOrigin = "") {
  if (!/^eqg:[a-f0-9]{64}$/.test(id)) throw Error("Invalid compiled archive identity")
  const route = "/zone-assets/" + id.slice(4) + "/continental_gateway.eqg"
  if (!serverOrigin) return route
  const origin = new URL(serverOrigin)
  if (origin.protocol !== "https:" && !(origin.protocol === "http:" && ["127.0.0.1","localhost"].includes(origin.hostname)))
    throw Error("Compiled assets require HTTPS or loopback HTTP")
  if (origin.username || origin.password) throw Error("Invalid asset server")
  return new URL(route,origin.origin).href
}

export function buildCompiledSurface(interior,id,serverOrigin=""){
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
    const options={signal:controller.signal,credentials:"omit",redirect:"error"}
    const url=compiledArchiveUrl(id,serverOrigin)
    const local=serverOrigin && ["127.0.0.1","localhost"].includes(new URL(serverOrigin).hostname)
    let response
    try { response=await fetch(url,options) }
    catch(error){if(!local||controller.signal.aborted)throw error}
    if(!response?.ok && local)response=await fetch("/zone-assets/continental_gateway.eqg",options)
    if(!response?.ok)throw Error("Compiled EQG archive unavailable on selected server")
    const length=Number(response.headers.get("content-length"))
    if(length>256*1024*1024)throw Error("EQG size exceeds limit")
    const bytes=await response.arrayBuffer()
    if(bytes.byteLength>256*1024*1024)throw Error("EQG size exceeds limit")
    if(!globalThis.crypto?.subtle)throw Error("SHA-256 unavailable in this webview")
    const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),b=>b.toString(16).padStart(2,"0")).join("")
    if(id!=="eqg:"+hash)throw Error("server/client archive digest mismatch")
    const decoded=await readStaticEqg(bytes,"continental_gateway")
    const collision=createLocalCollision(decoded)
    const scene=await createEqgScene(decoded)
    if(interior.disposed||controller.signal.aborted){scene.dispose();return}
    loaded=scene;group.add(scene.group);interior.localCollision=collision;release=retainCompiledSurface(id)
    interior.compiledStatus="Compiled EQG verified"
  }
  run().catch(error=>{
    if(controller.signal.aborted)return
    interior.compiledStatus="EQG load failed: "+error.message
    console.error(interior.compiledStatus)
  })
}
