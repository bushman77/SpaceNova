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
