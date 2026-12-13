import {createEqgScene} from "./eqg_scene.mjs"
import {unzlibSync} from "three/addons/libs/fflate.module.js"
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

const MAX_BYTES=256*1024*1024
const mib=n=>(n/1048576).toFixed(1)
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

// Bound both the HTTP request and the response body. Report actual bytes
// rather than relying on the server or proxy to supply Content-Length.
export async function downloadCompiledArchive(url,{signal,onProgress=()=>{},request=globalThis.fetch,timeoutMs=180000}={}){
  const controller=new AbortController()
  const cancel=()=>controller.abort()
  if(signal?.aborted)cancel()
  signal?.addEventListener("abort",cancel,{once:true})
  let timedOut=false
  const timeout=setTimeout(()=>{timedOut=true;cancel()},timeoutMs)
  let reader
  try{
    const response=await request(url,{signal:controller.signal,mode:"cors",credentials:"omit",redirect:"error"})
    if(!response.ok){const error=Error("HTTP "+response.status+" retrieving compiled EQG");error.status=response.status;throw error}
    const length=Number(response.headers.get("content-length"))
    if(length>MAX_BYTES)throw Error("EQG size exceeds limit")
    if(!response.body?.getReader)throw Error("Streaming response unavailable in this webview")
    reader=response.body.getReader()
    const chunks=[];let received=0
    onProgress(0,length)
    for(;;){
      const {done,value}=await reader.read()
      if(done)break
      received+=value.byteLength
      if(received>MAX_BYTES)throw Error("EQG size exceeds limit")
      chunks.push(value)
      onProgress(received,length)
    }
    if(!received)throw Error("Empty EQG response")
    const bytes=new Uint8Array(received);let offset=0
    for(const chunk of chunks){bytes.set(chunk,offset);offset+=chunk.byteLength}
    return bytes
  }catch(error){
    if(timedOut)throw Error("EQG download timed out; check the server or network connection")
    throw error
  }finally{
    clearTimeout(timeout)
    signal?.removeEventListener("abort",cancel)
    controller.abort()
    if(reader){try{reader.releaseLock()}catch{}}
  }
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
    const status=message=>{if(!controller.signal.aborted)interior.compiledStatus=message}
    const url=compiledArchiveUrl(id,serverOrigin)
    const local=serverOrigin && ["127.0.0.1","localhost"].includes(new URL(serverOrigin).hostname)
    const options={signal:controller.signal,onProgress:(received,total)=>{
      status("Downloading EQG · "+mib(received)+" MiB"+(total>0?" / "+mib(total)+" MiB":""))
    }}
    status("Connecting to world asset server…")
    let bytes
    try { bytes=await downloadCompiledArchive(url,options) }
    catch(error){
      if(!local||controller.signal.aborted)throw error
      bytes=await downloadCompiledArchive("/zone-assets/continental_gateway.eqg",options)
    }
    status("Verifying EQG SHA-256…");await nextPaint()
    if(!globalThis.crypto?.subtle)throw Error("SHA-256 unavailable in this webview")
    const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),b=>b.toString(16).padStart(2,"0")).join("")
    if(id!=="eqg:"+hash)throw Error("server/client archive digest mismatch")
    status("Decompressing EQG · 0%");await nextPaint()
    const decoded=await readStaticEqg(bytes,"continental_gateway",{inflate:inflateCompiledBlock,onProgress:async(done,total)=>{
      if(controller.signal.aborted)throw Error("EQG loading cancelled")
      status("Decompressing EQG · "+Math.floor(100*done/total)+"%")
      await nextPaint()
    }})
    status("Building collision index…");await nextPaint()
    const collision=createLocalCollision(decoded)
    status("Loading world textures…");await nextPaint()
    const scene=await createEqgScene(decoded,{onProgress:(done,total)=>status("Loading world textures · "+done+"/"+total)})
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
