// Install a hash-bound development candidate next to an existing compiled zone.
// Never writes over an existing revision and never publishes it.
import {readFile,lstat,writeFile,link,unlink} from "node:fs/promises"
import {createHash,randomUUID} from "node:crypto"
import {inflateSync} from "node:zlib"
import path from "node:path"
import {readStaticEqg} from "../apps/spacenova_web/assets/js/game/eqg_archive.mjs"
import {compileCollision} from "../apps/spacenova_web/assets/js/game/eqg_collision.mjs"
const root=path.resolve("assets/systems")
const [system,body,zone,revision,regionId]=process.argv.slice(2)
const id=/^[a-z][a-z0-9_]{0,31}$/
const hash=b=>createHash("sha256").update(b).digest("hex")
async function regular(file,cap){
  const s=await lstat(file)
  if(!s.isFile()||s.size>cap)throw Error("Invalid file: "+file)
  const raw=await readFile(file)
  if(raw.length>cap)throw Error("File too large: "+file)
  return raw
}
async function install(file,bytes){
  const temp=file+".tmp-"+randomUUID()
  try{
    await writeFile(temp,bytes,{flag:"wx",mode:0o600})
    try{await link(temp,file)}
    catch(e){
      if(e.code!=="EEXIST")throw e
      const old=await regular(file,128*1024*1024)
      if(old.length!==bytes.length||hash(old)!==hash(bytes))throw Error("Revision already contains different data: "+file)
    }
  }finally{await unlink(temp).catch(()=>{})}
}
async function run(){
  if(![system,body,zone].every(v=>typeof v==="string"&&id.test(v))||!/^[0-9]{4}$/.test(revision||"")||revision==="0000"||!regionId||!new RegExp("^"+system+":surface:"+body+":[a-z][a-z0-9_]{0,63}$").test(regionId)){
    throw Error("Usage: node scripts/prepare-zone.mjs SYSTEM BODY ZONE REVISION REGION_ID")
  }
  const dir=path.join(root,system,body,"zones",zone,"revisions",revision)
  const filename=zone+".eqg",raw=await regular(path.join(dir,filename),256*1024*1024),sha256=hash(raw)
  const mesh=await readStaticEqg(raw,zone,{inflate:(block,size)=>inflateSync(block,{maxOutputLength:size})})
  const collision=compileCollision(mesh,sha256)
  const manifest={schema:"spacenova.zone_candidate.v1",status:"candidate",system,body,zone,revision,region_id:regionId,coordinates:"east_up_south_metres",archive:{file:filename,bytes:raw.length,sha256},collision:{file:"collision.bin",bytes:collision.bytes.length,sha256:hash(collision.bytes),format:"SNC1",solid_triangles:collision.solidTriangles,cell_references:collision.cellReferences},geometry:{vertices:mesh.vertexCount,triangles:mesh.triangleCount,materials:mesh.materials.length,textures:mesh.textures.size},validation:{visual:"not_certified",collision:"candidate_only",spawn:"pending",interactions:"pending"}}
  await install(path.join(dir,"collision.bin"),collision.bytes)
  await install(path.join(dir,"manifest.json"),Buffer.from(JSON.stringify(manifest,null,2)+"\n"))
  console.log(JSON.stringify(manifest,null,2))
}
run().catch(e=>{console.error(e.message);process.exitCode=1})
