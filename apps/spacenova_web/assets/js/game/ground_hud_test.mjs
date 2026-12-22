import test from "node:test"
import assert from "node:assert/strict"
import {GroundHud,groundHudMode} from "./ground_hud.mjs"
const pose={room_id:"earth_surface",terrain_data_id:"eqg:"+"a".repeat(64)}
function element(){
  return {children:[],attrs:{},dataset:{},hidden:false,textContent:"",
    append(...children){this.children.push(...children)},
    setAttribute(k,v){this.attrs[k]=v},
    addEventListener(k,fn){this[k]=fn}
  }
}
test("ground HUD activates only on docked compiled monoscopic surfaces",()=>{
  assert.equal(groundHudMode(true,pose,"3d"),true)
  assert.equal(groundHudMode(false,pose,"3d"),false)
  assert.equal(groundHudMode(true,pose,"sbs"),false)
  assert.equal(groundHudMode(true,{...pose,terrain_data_id:"old"},"3d"),false)
})
test("optional windows toggle without changing original controllers and reset on exit",()=>{
  const root=element();root.ownerDocument={createElement:element}
  let inventory=0
  root.querySelector=()=>({click(){inventory++}})
  const hud=new GroundHud(root)
  assert.equal(hud.bar.hidden,true)
  hud.sync(true,pose,"3d")
  assert.equal(root.dataset.groundHud,"true")
  assert.equal(root.dataset.groundMap,"false")
  hud.buttons.get("map").click()
  assert.equal(root.dataset.groundMap,"true")
  hud.buttons.get("diagnostics").click()
  assert.equal(root.dataset.groundDiagnostics,"true")
  hud.buttons.get("inventory").click()
  assert.equal(inventory,1)
  hud.setStatus("Movement paused")
  assert.equal(hud.status.hidden,false)
  hud.sync(true,pose,"3d")
  assert.equal(root.dataset.groundMap,"true")
  hud.sync(false,null,"3d")
  assert.deepEqual(root.dataset,{})
  assert.equal(hud.bar.hidden,true)
  assert.equal(hud.status.hidden,true)
  hud.sync(true,pose,"3d")
  assert.equal(root.dataset.groundMap,"false")
  assert.equal(root.dataset.groundDiagnostics,"false")
})

test("walking layout persists independently of ground HUD visibility",()=>{
  const root=element(), stored=new Map()
  root.ownerDocument={createElement:element,defaultView:{localStorage:{
    getItem:k=>stored.get(k),setItem:(k,v)=>stored.set(k,v)
  }}}
  stored.set("spacenova:walking-stick-layout","standard")
  const hud=new GroundHud(root)
  let changes=0;hud.onLayoutChange=()=>changes++
  assert.equal(hud.walkingLayout,"left_turn")
  hud.sync(true,pose,"3d")
  hud.controllerButton.click()
  assert.equal(hud.controllerPanel.hidden,false)
  hud.layoutButton.click()
  assert.equal(hud.walkingLayout,"right_turn")
  assert.equal(changes,1)
  hud.showStickSample({connected:true,left_x:1,right_x:0})
  assert.match(hud.stickReadout.textContent,/Left X 1.00/)
  hud.sync(false,null,"3d")
  assert.equal(hud.controllerPanel.hidden,true)
  assert.equal(new GroundHud(root).walkingLayout,"right_turn")
})

test("yard directions survive transient status and surface transfers, then clear on a new join",()=>{
  const root=element()
  root.ownerDocument={createElement:element}
  const hud=new GroundHud(root)
  assert.equal(hud.assignment.hidden,true)
  hud.setAssignment({step:4,hint:"See Anika in green."})
  hud.sync(true,pose,"3d")
  hud.setStatus("Loading")
  hud.setStatus("")
  hud.sync(false,null,"3d")
  hud.sync(true,pose,"3d")
  assert.equal(hud.assignment.textContent,"See Anika in green.")
  assert.equal(hud.assignment.hidden,false)
  hud.setAssignment({step:7,hint:"Yard training complete",complete:true})
  assert.equal(hud.assignment.textContent,"Yard training complete")
  hud.setAssignment(null)
  assert.equal(hud.assignment.hidden,true)
  assert.equal(hud.assignment.textContent,"")
})
