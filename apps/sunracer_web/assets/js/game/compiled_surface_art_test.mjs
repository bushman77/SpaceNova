import test from "node:test"
import assert from "node:assert/strict"
import {compiledArchiveUrl,downloadCompiledArchive,inflateCompiledBlock} from "./compiled_surface_art.mjs"
import {deflateSync} from "node:zlib"

const digest="a".repeat(64),id="eqg:"+digest
const route="/zone-assets/"+digest+"/continental_gateway.eqg"
test("request exactly the server-announced digest from configured origin",()=>{
  assert.equal(compiledArchiveUrl(id,"https://spacenova.info"),"https://spacenova.info"+route)
  assert.equal(compiledArchiveUrl(id,"http://127.0.0.1:4000"),"http://127.0.0.1:4000"+route)
  assert.equal(compiledArchiveUrl(id),route)
})
test("reject malformed digests, insecure remote origins and URL credentials",()=>{
  assert.throws(()=>compiledArchiveUrl("eqg:../secret","https://spacenova.info"))
  assert.throws(()=>compiledArchiveUrl(id,"http://spacenova.info"))
  assert.throws(()=>compiledArchiveUrl(id,"https://user:password@spacenova.info"))
})

test("stream archive bytes and report download progress",async()=>{
  const progress=[]
  const body=new Uint8Array([1,2,3,4])
  const bytes=await downloadCompiledArchive("https://spacenova.info/zone-assets/test",{
    request:async()=>new Response(body,{headers:{"content-length":"4"}}),
    onProgress:(received,total)=>progress.push([received,total])
  })
  assert.deepEqual(bytes,body)
  assert.deepEqual(progress[0],[0,4])
  assert.deepEqual(progress.at(-1),[4,4])
})
test("reject missing archives and oversized advertised responses",async()=>{
  await assert.rejects(downloadCompiledArchive("https://spacenova.info",{
    request:async()=>new Response("",{status:404})
  }),/HTTP 404/)
  await assert.rejects(downloadCompiledArchive("https://spacenova.info",{
    request:async()=>new Response("x",{headers:{"content-length":"268435457"}})
  }),/size exceeds/)
})
test("a stalled request fails with a visible timeout",async()=>{
  await assert.rejects(downloadCompiledArchive("https://spacenova.info",{
    timeoutMs:5,
    request:(_url,{signal})=>new Promise((_,reject)=>{
      signal.addEventListener("abort",()=>reject(new Error("aborted")),{once:true})
    })
  }),/download timed out/)
})
test("bundled zlib decoder reads a full PFS block and rejects length mismatches",()=>{
  const bytes=new Uint8Array(8192).map((_,i)=>i%251)
  const compressed=deflateSync(bytes)
  assert.deepEqual(inflateCompiledBlock(compressed,bytes.length),bytes)
  assert.throws(()=>inflateCompiledBlock(compressed,bytes.length-1),/length mismatch/)
  assert.throws(()=>inflateCompiledBlock(compressed,8193),/bounds/)
})
