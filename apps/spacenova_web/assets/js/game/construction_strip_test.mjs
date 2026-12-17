import {test} from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {Group} from "three"
import {EquipmentGhost} from "./equipment_ghost.mjs"
import {ConstructionStrip,piecePaths,pieceWindow} from "./construction_strip.mjs"

const source=readFileSync(new URL("../../../../core/lib/core/world/construction_blueprints.ex",import.meta.url),"utf8")
const designs=Array.from(source.matchAll(/id: "([^"]+)", name: "([^"]+)", size_m: (\[[^\]]+\]),\s+shape: "([^"]+)", group: "([^"]+)", socket: "([^"]+)", granite: (\d+)/g),
  ([,id,name,size,shape,group,socket,cost])=>({id,name,size_m:JSON.parse(size),shape,group,socket,granite:Number(cost)}))

test("all masonry designs have distinct artwork and the focused icon is centred across wraparound",()=>{
  assert.equal(designs.length,22)
  assert.equal(new Set(designs.map(b=>JSON.stringify(piecePaths(b.shape)))).size,22)
  for(const b of designs){
    const row=pieceWindow(designs,b.id)
    assert.equal(row.length,9)
    assert.equal(row[4].piece,b)
    assert.deepEqual(row.map(p=>p.offset),[-4,-3,-2,-1,0,1,2,3,4])
    assert.equal(new Set(row.map(p=>p.piece.id)).size,9)
  }
  assert.equal(pieceWindow(designs,designs[0].id)[3].piece,designs.at(-1))
  assert.equal(pieceWindow(designs.slice(0,2),designs[0].id).length,2)
  assert.deepEqual(pieceWindow(designs,"locked"),[])
})

function setup(){
  const pending=[],selected=[]
  const ctx={id:"zone",interior:{node:new Group()},world:{ground:()=>0,clearBox:()=>true},
    pose:{x:90,y:0,z:2.5,yaw:0,pitch:0},channel:{push(event,data){
      assert.equal(event,"construction_descriptor")
      assert.equal(data.slot,"secondary")
      const blueprint=designs.find(b=>b.id===data.blueprint_id)
      return {receive(k,fn){
        if(k==="ok")pending.push(()=>fn({blueprint,surface_revision:"zone",can_confirm:false,granite_held:12,
          collision:{size_m:blueprint.size_m},interaction:{position_m:[0,0,0],radius_m:1}}))
        return this
      }}
    }}}
  const ghost=Object.assign(Object.create(EquipmentGhost.prototype),{
    generation:0,context:()=>ctx,getBlueprints:()=>designs,onBlueprint:id=>selected.push(id),
    rotate:{},survey:{},panel:{},status:{},confirm:{},hint:{},
    strip:{show(list,id){this.selected=id},hide(){this.selected=null}}
  })
  function wheel(deltaY,options={}){
    let stopped=false
    ghost.wheel({deltaY,deltaX:0,timeStamp:10,preventDefault(){},stopImmediatePropagation(){stopped=true},...options})
    return stopped
  }
  return {ghost,wheel,ctx,pending,selected}
}
test("rapid wheel changes revoke the old survey and ignore late descriptor replies",async()=>{
  const {ghost,wheel,ctx,pending,selected}=setup()
  const start=ghost.startConstruction(designs[0],"secondary")
  pending.shift()();await start
  ghost.active.approved=true
  assert.equal(wheel(-100),true)
  assert.equal(ghost.strip.selected,designs.at(-1).id)
  assert.ok(!ghost.active.approved)
  wheel(0,{deltaX:100})
  wheel(100)
  assert.equal(ghost.strip.selected,designs[1].id)
  pending.reverse().forEach(f=>f())
  await Promise.resolve()
  assert.equal(ghost.active.descriptor.blueprint.id,designs[1].id)
  assert.equal(selected.at(-1),designs[1].id)
  assert.equal(ctx.interior.node.children.length,2)
  ghost.active.busy=true
  wheel(100)
  assert.equal(pending.length,3)
  ghost.cancel()
  assert.equal(ghost.strip.selected,null)
  assert.equal(ctx.interior.node.children.length,0)
  assert.equal(wheel(100),false)
})
test("height, rotation, trackpad deltas and claim mode stay separate from piece selection",async()=>{
  const {ghost,wheel,pending}=setup()
  const start=ghost.startConstruction(designs[0],"secondary")
  pending.shift()();await start
  wheel(-100,{ctrlKey:true})
  assert.equal(ghost.active.lift,1)
  wheel(16)
  assert.equal(ghost.active.blueprintId,designs[0].id)
  wheel(16)
  assert.equal(ghost.active.blueprintId,designs[1].id)
  pending.shift()();await Promise.resolve()
  wheel(0,{deltaX:100,shiftKey:true})
  assert.equal(ghost.active.rotation,Math.PI/2)
  assert.equal(pending.length,0)
  ghost.inputBlocked=()=>true
  assert.equal(wheel(100),false)
  ghost.inputBlocked=()=>false
  ghost.cancel()
  ghost.active={projectorClaim:true,model:{},rotation:0,ctx:ghost.context()}
  wheel(100)
  assert.equal(ghost.active.rotation,Math.PI/12)
  assert.equal(ghost.strip.selected,null)
})

test("the strip displays the requested piece and price, handles icon clicks and hides on exit",()=>{
  const parts={},steps=[]
  const element=()=>({dataset:{},append(child){this.child=child},setAttribute(k,v){this[k]=v},
    replaceChildren(...children){this.children=children}})
  const root={ownerDocument:{createElement:element,createElementNS:element},
    querySelector(key){return parts[key]=element()},addEventListener(key,fn){this[key]=fn}}
  const strip=new ConstructionStrip(root,n=>steps.push(n))
  strip.show(designs,designs[0].id)
  const row=parts[".build-pieces"].children
  assert.equal(row[4]["aria-pressed"],"true")
  assert.equal(parts[".build-cost"].textContent,"6 granite / block")
  assert.equal(parts[".build-name"].textContent,"Granite foundation")
  root.click({target:{closest:()=>row[6]}})
  assert.deepEqual(steps,[2])
  strip.show([...designs],designs[0].id)
  assert.equal(parts[".build-pieces"].children,row)
  strip.show(designs,designs[2].id)
  assert.equal(parts[".build-name"].textContent,"Granite doorway")
  assert.equal(parts[".build-cost"].textContent,"5 granite")
  strip.hide()
  assert.equal(root.hidden,true)
  strip.show(designs,designs[2].id)
  assert.equal(root.hidden,false)
})
