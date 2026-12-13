// Local development inspection only; no publication or repository upload.
import {readFile,stat} from "node:fs/promises"
import {createHash} from "node:crypto"
import {inflateSync} from "node:zlib"
import {readStaticEqg} from "../apps/spacenova_web/assets/js/game/eqg_archive.mjs"
const [file,zone]=process.argv.slice(2)
if(!file||!zone){console.error("Usage: node scripts/inspect-eqg.mjs FILE.eqg ZONE_NAME");process.exit(2)}
try{
  const info=await stat(file)
  if(!info.isFile()||info.size>256*1024*1024)throw Error("Invalid archive size or type")
  const raw=await readFile(file)
  const mesh=await readStaticEqg(raw,zone,{inflate:(block,size)=>inflateSync(block,{maxOutputLength:size})})
  const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity]
  for(let i=0;i<mesh.positions.length;i++){const k=i%3;min[k]=Math.min(min[k],mesh.positions[i]);max[k]=Math.max(max[k],mesh.positions[i])}
  console.log(JSON.stringify({status:"static_profile_verified_not_published",zone,bytes:raw.length,sha256:createHash("sha256").update(raw).digest("hex"),vertices:mesh.vertexCount,triangles:mesh.triangleCount,materials:mesh.materials.length,textures:mesh.textures.size,bounds_east_up_south_m:{min,max}},null,2))
}catch(e){console.error(e.message);process.exitCode=1}
