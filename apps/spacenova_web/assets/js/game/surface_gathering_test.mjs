import test from "node:test"
import assert from "node:assert/strict"
import {nearestResource,resourceVisualSeed} from "./surface_gathering.mjs"
import {readFileSync} from "node:fs"

test("nearest node only within interaction reach", () => {
  const a = {id:"a",x:2,z:0}, b = {id:"b",x:0,z:1}
  assert.equal(nearestResource([a,b],{x:0,z:0}),b)
  assert.equal(nearestResource([a],{x:0,z:0}),a)
  assert.equal(nearestResource([a],{x:-.01,z:0}),null)
  assert.equal(nearestResource([a],null),null)
})

test("gather request contains node identity and observed generation", () => {
  const source = readFileSync(new URL("./surface_gathering.mjs",import.meta.url),"utf8")
  assert.match(source,/push\("gather_surface_resource",\{node_id:node.id,generation:node.generation\},5000\)/)
  const client = readFileSync(new URL("./client.js",import.meta.url),"utf8")
  assert.match(client,/event.code !== "KeyG"/)
  assert.match(source,/push\("cut_surface_resource",\{node_id:node.id,generation:node.generation,slot:cut.slot\},5000\)/)
  assert.match(client,/surfaceGathering.release\(\)/)
})

test("resource mesh variation is stable per identity and not uniform",()=>{
  const ids=["scrap-1","scrap-2","cell-1","branch-1"]
  const values=ids.map(resourceVisualSeed)
  assert.deepEqual(ids.map(resourceVisualSeed),values)
  assert.equal(new Set(values).size,ids.length)
  assert.ok(values.every(n=>n>=0&&n<1))
})
