import test from "node:test"
import assert from "node:assert/strict"
import {compiledArchiveUrl} from "./compiled_surface_art.mjs"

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
