import test from "node:test"
import assert from "node:assert/strict"
import {StationDialogueGamepad} from "./station_dialogue_gamepad.mjs"

test("first choice highlights; navigation wraps and confirmation is edge-triggered", () => {
  let focused = null, cancels = 0, busy = false
  const buttons = [0,1,2].map(id=>({id, marked:false, clicks:0,
    setAttribute(){this.marked=true}, removeAttribute(){this.marked=false},
    focus(){focused=this}, click(){this.clicks++}}))
  const menu = new StationDialogueGamepad({active:()=>true,options:()=>buttons,
    activeElement:()=>focused,canConfirm:()=>!busy,onCancel:()=>cancels++})
  menu.input()
  assert.equal(buttons[0].marked,true)
  menu.input({direction:-1})
  assert.equal(buttons[2].marked,true)
  menu.input({direction:-1})
  assert.equal(buttons[2].marked,true)
  menu.input({confirm:true})
  menu.input({confirm:true})
  assert.equal(buttons[2].clicks,1)
  menu.input()
  busy=true
  menu.input({confirm:true})
  assert.equal(buttons[2].clicks,1)
  menu.input({cancel:true})
  assert.equal(cancels,1)
  assert.equal(buttons[2].marked,false)
})

test("new options are highlighted and a held confirmation never selects a new response", () => {
  let focused=null, choices=[]
  const button=()=>({clicks:0,setAttribute(){},removeAttribute(){},focus(){focused=this},click(){this.clicks++}})
  const menu=new StationDialogueGamepad({active:()=>true,options:()=>choices,
    activeElement:()=>focused,canConfirm:()=>true,onCancel:()=>{}})
  menu.input({confirm:true})
  choices=[button()]
  menu.input({confirm:true})
  assert.equal(choices[0].clicks,0)
  menu.input()
  menu.input({confirm:true})
  assert.equal(choices[0].clicks,1)
  choices=[button()]
  menu.input({confirm:true})
  assert.equal(choices[0].clicks,0)
})
