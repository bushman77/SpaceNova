import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {inflateCompiledBlock} from "./compiled_surface_art.mjs"
import {REQUIRED_EARTH_ID,worldDigest,checkRequiredWorld,importRequiredWorld,readInstalledWorld} from "./world_assets.mjs"
import {deflateSync} from "node:zlib"

test("launcher verifies and imports the exact required world before game startup",async()=>{
  const calls=[]
  const invoke=async(command,args)=>{calls.push({command,args});return command==="world_asset_check"?14426399:true}
  assert.equal(await checkRequiredWorld(invoke),14426399)
  assert.equal(await importRequiredWorld(invoke),true)
  assert.deepEqual(calls,["world_asset_check","world_asset_import"].map(command=>({command,args:{digest:worldDigest(REQUIRED_EARTH_ID)}})))
  await assert.rejects(checkRequiredWorld(async()=>{throw Error("World missing")}),/World missing/)
})
test("renderer reads only the exact announced revision via local native IPC",async()=>{
  const id="eqg:"+"b".repeat(64)
  const bytes=await readInstalledWorld(id,async(command,args)=>{
    assert.equal(command,"world_asset_read")
    assert.equal(args.digest,"b".repeat(64))
    return new Uint8Array([1,2,3]).buffer
  })
  assert.deepEqual(bytes,new Uint8Array([1,2,3]))
  await assert.rejects(readInstalledWorld("eqg:../secret",()=>{throw Error("Unexpected IPC")}),/Invalid compiled world identity/)
  await assert.rejects(readInstalledWorld(id,async()=>new ArrayBuffer(0)),/Invalid local world archive size/)
  await assert.rejects(readInstalledWorld(id,async()=>{throw Error("World archive SHA-256 mismatch")}),/SHA-256 mismatch/)
  const source=readFileSync(new URL("./compiled_surface_art.mjs",import.meta.url),"utf8")
  assert.match(source,/await readInstalledWorld\(id\)/)
  assert.doesNotMatch(source,/\bfetch\s*\(|\/zone-assets\//)
})
test("bundled zlib decoder reads a full PFS block and rejects length mismatches",()=>{
  const bytes=new Uint8Array(8192).map((_,i)=>i%251)
  const compressed=deflateSync(bytes)
  assert.deepEqual(inflateCompiledBlock(compressed,bytes.length),bytes)
  assert.throws(()=>inflateCompiledBlock(compressed,bytes.length-1),/length mismatch/)
  assert.throws(()=>inflateCompiledBlock(compressed,8193),/bounds/)
})
