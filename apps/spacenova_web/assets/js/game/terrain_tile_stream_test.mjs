import test from "node:test"
import assert from "node:assert/strict"
import {TerrainTileStream} from "./terrain_tile_stream.mjs"

const info={body_id:"earth",datum:"EGM2008",revision:"v1",side:33,tile_bytes:4356,
  encoding:"int32-le-decimetres",nodata:-2147483648,max_level:5,max_tiles:2}
const samples=Buffer.alloc(4356).toString("base64")
function harness(reply=(p)=>p.op==="info"?info:{
  revision:"v1",tiles:p.keys.map(key=>({key,samples}))
}){
  let clock=0
  const pushes=[]
  const channel={state:"joined",push(event,payload){
    pushes.push({event,payload,clock})
    const response=reply(payload)
    const receipt={receive(status,callback){
      if(status==="ok")queueMicrotask(()=>callback(response))
      return receipt
    }}
    return receipt
  }}
  const stream=new TerrainTileStream({now:()=>clock,wait:async ms=>{clock+=ms}})
  return {stream,channel,pushes}
}
test("serial batches honor cooldown and deliver requested keys",async()=>{
  const {stream,channel,pushes}=harness()
  const keys=[["px",0,0,0],["nx",0,0,0],["py",0,0,0]]
  const seen=[]
  assert.deepEqual(await stream.load(channel,keys,t=>seen.push(t.key)),{revision:"v1",count:3})
  assert.deepEqual(seen,keys)
  assert.deepEqual(pushes.map(p=>p.clock),[0,550,1100])
  assert.ok(pushes.every(p=>p.event==="terrain_tiles"))
})
test("stale or mismatched response never yields geometry",async()=>{
  for(const reply of [
    p=>p.op==="info"?info:{revision:"old",tiles:p.keys.map(key=>({key,samples}))},
    p=>p.op==="info"?info:{revision:"v1",tiles:[{key:["nx",0,0,0],samples}]}
  ]){
    const {stream,channel}=harness(reply)
    const seen=[]
    await assert.rejects(stream.load(channel,[["px",0,0,0]],t=>seen.push(t)))
    assert.equal(seen.length,0)
  }
})
test("cancellation and channel departure stop delivery",async()=>{
  const {stream,channel,pushes}=harness()
  const work=stream.load(channel,[["px",0,0,0]])
  stream.cancel()
  await assert.rejects(work,/cancelled/)
  assert.equal(pushes.length,0)
  channel.state="closed"
  await assert.rejects(stream.load(channel,[["px",0,0,0]]),/cancelled/)
})
test("invalid key sets are refused before any network request",async()=>{
  const {stream,channel,pushes}=harness()
  await assert.rejects(stream.load(channel,[["px",0,0,0],["px",0,0,0]]))
  await assert.rejects(stream.load(channel,[]))
  assert.equal(pushes.length,0)
})
