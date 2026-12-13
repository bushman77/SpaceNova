// Loopback-only local developer preview; never a production asset server.
import {createServer} from "node:http"
import {readFile,stat} from "node:fs/promises"
import {createHash} from "node:crypto"
import path from "node:path"
import {fileURLToPath} from "node:url"
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),"..")
const assets=path.join(root,"apps/spacenova_web/assets")
const vendor=path.join(assets,"node_modules/three")
const zone=process.argv[3]||"continental_gateway"
const archive=path.resolve(process.argv[2]||path.join(root,"assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg"))
if(!/^[a-z][a-z0-9_]{0,31}$/.test(zone))throw Error("Invalid zone")
const info=await stat(archive)
if(!info.isFile()||info.size>256*1024*1024)throw Error("Invalid archive size/type")
const raw=await readFile(archive)
const manifest=JSON.stringify({zone,bytes:raw.length,sha256:createHash("sha256").update(raw).digest("hex")})
const files=new Map([
  ["/",["scripts/eqg-preview/index.html","text/html; charset=utf-8"]],
  ["/preview.mjs",["scripts/eqg-preview/preview.mjs","text/javascript; charset=utf-8"]],
  ...["eqg_archive.mjs","eqg_scene.mjs"].map(n=>["/game/"+n,[path.join(assets,"js/game",n),"text/javascript; charset=utf-8"]]),
  ...["three.module.js","three.core.js"].map(n=>["/vendor/"+n,[path.join(vendor,"build",n),"text/javascript; charset=utf-8"]]),
  ["/vendor/OrbitControls.js",[path.join(vendor,"examples/jsm/controls/OrbitControls.js"),"text/javascript; charset=utf-8"]]
])
const content=new Map()
for(const [route,[file,type]] of files)content.set(route,{body:await readFile(path.resolve(root,file)),type})
content.set("/manifest.json",{body:manifest,type:"application/json"})
content.set("/zone.eqg",{body:raw,type:"application/octet-stream"})
const host="127.0.0.1",port=4178
const server=createServer((req,res)=>{
  if(req.headers.host!==host+":"+port||req.method!=="GET"){res.writeHead(403).end();return}
  const item=content.get(req.url)
  if(!item){res.writeHead(404).end();return}
  res.writeHead(200,{"Content-Type":item.type,"Cache-Control":"no-store","X-Content-Type-Options":"nosniff","Content-Security-Policy":"default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' blob:; connect-src 'self'; object-src 'none'; frame-ancestors 'none'"}).end(item.body)
})
server.listen(port,host,()=>console.log("SpaceNova EQG preview: http://"+host+":"+port+"/\nArchive: "+archive+"\nDevelopment only. Ctrl+C to stop."))
