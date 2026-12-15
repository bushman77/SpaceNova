import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {checkGameContent,checkPublishedWorld} from "../../../apps/spacenova_web/assets/js/game/world_assets.mjs"

test("normal publishing gate stays closed; remote origins cannot invoke local readiness",async()=>{
  await assert.rejects(checkPublishedWorld(),/published game assets/)
  let calls=0
  for(const origin of ["https://spacenova.info","http://localhost:4000","http://127.0.0.1:4001"])
    await assert.rejects(checkGameContent(origin,()=>{calls++}))
  assert.equal(calls,0)
})
test("exact loopback requires successful native attestation",async()=>{
  await assert.rejects(checkGameContent("http://127.0.0.1:4000",async()=>{throw Error("disabled")}),/disabled/)
  assert.equal(await checkGameContent("http://127.0.0.1:4000",async(name,args)=>{
    assert.equal(name,"local_equipment_playtest_check")
    assert.equal(args.origin,"http://127.0.0.1:4000")
  }),"local_playtest")
  const rust=readFileSync(new URL("../src-tauri/src/world_assets.rs",import.meta.url),"utf8")
  assert.match(rust,/!cfg!\(debug_assertions\)/)
  assert.match(rust,/SPACENOVA_LOCAL_PLAYTEST/)
})
