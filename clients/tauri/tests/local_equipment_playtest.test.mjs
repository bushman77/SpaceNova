import test from "node:test"
import assert from "node:assert/strict"
import {checkGameContent,checkPublishedWorld} from "../../../apps/spacenova_web/assets/js/game/world_assets.mjs"

test("content gate invokes patcher and stays closed on failure",async()=>{
  await assert.rejects(checkPublishedWorld("http://127.0.0.1:4000",async()=>{throw Error("unavailable")}),/unavailable/)
  assert.equal(await checkGameContent("http://127.0.0.1:4000",async(name,args)=>{
    assert.equal(name,"patch_game_content")
    assert.equal(args.origin,"http://127.0.0.1:4000")
  }),"published")
})
