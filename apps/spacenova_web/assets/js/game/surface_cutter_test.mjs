import test from "node:test"
import assert from "node:assert/strict"
import {aimedMineral,sameDeposit} from "./surface_cutter.mjs"

test("cutter chooses the nearest in-range aimed deposit, not salvage or behind the player",()=>{
  const pose={x:0,z:0,yaw:0}
  const rock={id:"rock",method:"cut",x:0,z:-3,generation:0}
  const ore={id:"ore",method:"cut",x:.2,z:-2,generation:0}
  const scrap={id:"scrap",method:"hand",x:0,z:-1}
  const behind={id:"behind",method:"cut",x:0,z:2}
  assert.equal(aimedMineral([rock,ore,scrap,behind],pose),ore)
  assert.equal(aimedMineral([behind,scrap],pose),null)
  assert.equal(aimedMineral([rock],{...pose,yaw:Math.PI/2}),null)
  assert.equal(aimedMineral([{...rock,z:-4.01}],pose),null)
  assert.equal(aimedMineral([rock],{...pose,yaw:NaN}),null)
})
test("a replacement generation cannot continue an old cut",()=>{
  const node={id:"rock",generation:0}
  assert.equal(sameDeposit(node,{...node}),true)
  assert.equal(sameDeposit(node,{...node,generation:1}),false)
  assert.equal(sameDeposit(node,null),false)
})
