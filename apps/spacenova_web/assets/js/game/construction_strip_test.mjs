import {test} from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {Group} from "three"
import {EquipmentGhost} from "./equipment_ghost.mjs"
import {ConstructionStrip,groupOf,groupRow,groupsOf,piecePaths} from "./construction_strip.mjs"

const source=readFileSync(new URL("../../../../core/lib/core/world/construction_blueprints.ex",import.meta.url),"utf8")
const designs=Array.from(source.matchAll(/id: "([^"]+)", name: "([^"]+)", size_m: (\[[^\]]+\]),\s+shape: "([^"]+)", group: "([^"]+)", socket: "([^"]+)", granite: (\d+)/g),
  ([,id,name,size,shape,group,socket,cost])=>({id,name,size_m:JSON.parse(size),shape,group,socket,granite:Number(cost)}))

test("all masonry designs have distinct artwork and sit in exactly one category row",()=>{
  assert.equal(designs.length,23)
  assert.equal(new Set(designs.map(b=>JSON.stringify(piecePaths(b.shape)))).size,23)
  const groups=groupsOf(designs)
  assert.equal(new Set(groups).size,groups.length)
  assert.ok(groups.includes("Storage"))
  for(const b of designs){
    const row=groupRow(designs,b.id)
    assert.equal(row.length,10)
    // The selected piece appears once, and the row never mixes categories.
    assert.equal(row.filter(c=>c.active).length,1)
    assert.equal(row.find(c=>c.active).piece,b)
    for(const {piece} of row)if(piece)assert.equal(groupOf(piece),groupOf(b))
    const shown=row.filter(c=>c.piece).map(c=>c.piece.id)
    assert.equal(new Set(shown).size,shown.length)
  }
  // A short category is padded with empty slots rather than wrapped into its
  // neighbours, so the strip keeps one width as you move between categories.
  const storage=designs.filter(b=>groupOf(b)==="Storage")
  assert.equal(groupRow(designs,storage[0].id).filter(c=>c.piece).length,storage.length)
  assert.deepEqual(groupRow(designs,"locked"),[])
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

test("the strip shows one category with its materials, and routes piece and tab clicks",()=>{
  const parts={},chosen=[],groups=[]
  const element=()=>({dataset:{},classList:{add(){}},
    append(...kids){this.children=(this.children||[]).concat(kids)},
    setAttribute(k,v){this[k]=v},replaceChildren(...kids){this.children=kids}})
  const root={ownerDocument:{createElement:element,createElementNS:element},
    querySelector(key){return parts[key]=element()},addEventListener(key,fn){this[key]=fn}}
  const strip=new ConstructionStrip(root,c=>chosen.push(c),name=>groups.push(name))
  const click=el=>root.click({target:{closest:sel=>
    sel==='button[data-group]'?(el.dataset.group?el:null):
    sel==='button[data-step]'?(el.dataset.step?el:null):(el.dataset.piece?el:null)}})

  strip.show(designs,designs[0].id,12)
  assert.equal(parts[".build-name"].textContent,"Granite foundation")
  assert.equal(parts[".build-group"].textContent,"Foundations")
  // Foundations holds one design, so the row is one piece and nine empty slots.
  assert.equal(parts[".build-count"].textContent,"01 / 01")
  const row=parts[".build-pieces"].children
  assert.equal(row.length,10)
  assert.equal(row[0]["aria-pressed"],"true")
  assert.equal(row[1].disabled,true)
  // Affordable: six granite against twelve held, so no shortfall marking.
  const line=parts[".build-materials"].children[0]
  assert.equal(line.className,"build-material")
  assert.equal(line.children[1].textContent,"6 (12)")

  const tabs=parts[".build-tabs"].children
  assert.deepEqual(tabs.map(t=>t.textContent),
    ["Foundations","Walls","Openings","Supports","Floors","Roofs","Access","Storage"])
  assert.equal(tabs[0]["aria-pressed"],"true")
  click(tabs[7])
  assert.deepEqual(groups,["Storage"])

  // A poll with the same selection and purse must not rebuild the row.
  strip.show([...designs],designs[0].id,12)
  assert.equal(parts[".build-pieces"].children,row)

  // Short of granite marks the material and the icons that cannot be afforded.
  strip.show(designs,designs[0].id,1)
  assert.equal(parts[".build-materials"].children[0].className,"build-material short")
  assert.equal(parts[".build-materials"].children[0].children[1].textContent,"6 (1)")

  strip.show(designs,designs[2].id,12)
  assert.equal(parts[".build-name"].textContent,"Granite doorway")
  assert.equal(parts[".build-group"].textContent,"Openings")
  assert.equal(parts[".build-count"].textContent,"01 / 03")
  click(parts[".build-pieces"].children[1])
  assert.deepEqual(chosen,[designs[3].id])

  strip.hide()
  assert.equal(root.hidden,true)
  strip.show(designs,designs[2].id,12)
  assert.equal(root.hidden,false)
})
