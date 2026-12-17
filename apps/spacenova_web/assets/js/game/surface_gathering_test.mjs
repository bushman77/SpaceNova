import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {nearestResource,resourceVisualSeed,SurfaceGathering} from "./surface_gathering.mjs"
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
  assert.match(client,/event.code !== "KeyE"/)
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

test("holding a cutter fires into empty space, tracks the moving aim and only mines a deposit",()=>{
  const calls=[],prompt={style:{},textContent:""}
  const channel={state:"joined",push(event,payload){
    calls.push({event,payload})
    return {receive(){return this}}
  }}
  const context={id:"zone",channel,interior:{node:new THREE.Group()}}
  const gathering=new SurfaceGathering({querySelector:()=>prompt},()=>{})
  const pose={x:0,y:0,z:0,yaw:0,pitch:0}
  gathering.sync(context,pose,true,0)
  const s=gathering.state
  s.enabled=true
  s.power={slots:{primary:{ready:true,item_id:"basic_cutter",name:"Basic Cutter"}},charge_j:60000,capacity_j:60000,cost_j:6000}
  s.nodes=[{id:"ore",name:"Iron ore",x:0,y:0,z:-3,method:"cut",target_height:.7,target_radius:.6,generation:0,quantity:2}]
  assert.equal(gathering.press("mouse-left"),true)
  gathering.sync(context,pose,true,10)
  assert.equal(s.effect.group.visible,true)
  assert.equal(s.cut,null)
  const initial=s.effect.ray.position.clone()
  gathering.sync(context,{...pose,x:.3,yaw:.1},true,20)
  assert.ok(initial.distanceTo(s.effect.ray.position)>0)
  assert.equal(calls.filter(c=>c.event==="cut_surface_resource").length,0)
  gathering.sync(context,{...pose,pitch:-.35},true,30)
  assert.equal(s.cut.node.id,"ore")
  assert.equal(calls.filter(c=>c.event==="cut_surface_resource").length,1)
  gathering.sync(context,pose,true,40)
  assert.equal(s.cut,null)
  assert.equal(s.effect.group.visible,true)
  assert.equal(calls.filter(c=>c.event==="cancel_surface_cut").length,1)
  gathering.release("mouse-left")
  assert.equal(s.effect,null)
  gathering.clear()
})

test("rock fragments appear only on a confirmed new harvest and are cleaned up",()=>{
  for(const already_collected of [false,true]){
    const calls=[]
    const channel={state:"joined",push(event,payload){
      const call={event,payload,handlers:{}}
      calls.push(call)
      return {receive(kind,handler){call.handlers[kind]=handler;return this}}
    }}
    const interior={node:new THREE.Group()},context={id:"zone",channel,interior}
    const gathering=new SurfaceGathering({querySelector:()=>null},()=>{})
    const pose={x:0,y:0,z:0,yaw:0,pitch:-.35}
    const node={id:"granite",name:"Granite",item_id:"granite",shape:"deposit",method:"cut",
      x:0,y:0,z:-3,target_height:.7,target_radius:.6,collision_radius:.95,generation:0,quantity:12}
    const time=performance.now()
    gathering.sync(context,pose,true,time)
    calls[0].handlers.ok({enabled:true,surface_revision:"zone",nodes:[node],
      power:{slots:{primary:{ready:true,item_id:"basic_cutter",name:"Basic Cutter"}},charge_j:60000,capacity_j:60000,cost_j:6000}})
    const state=gathering.state
    const marker=state.objects.get(node.id)
    assert.ok(marker.userData.mineralMesh)
    assert.equal(gathering.collidersFor("zone").length,1)
    assert.deepEqual(gathering.collidersFor("other"),[])
    gathering.sync(context,pose,true,time+10)
    gathering.press("mouse-left")
    gathering.sync(context,pose,true,time+20)
    assert.equal(state.bursts.length,0)
    assert.ok(state.effect.impact.visible)
    const cut=calls.find(c=>c.event==="cut_surface_resource")
    cut.handlers.ok({node_id:node.id,generation:0,complete:true,name:"Granite",quantity:node.quantity,already_collected})
    assert.equal(state.message,already_collected?"Resource already collected":"+12 Granite · Backpack [I]")
    assert.equal(state.objects.has(node.id),false)
    assert.deepEqual(gathering.collidersFor("zone"),[])
    assert.equal(marker.parent,null)
    assert.equal(state.bursts.length,already_collected?0:1)
    const burst=state.bursts[0]
    gathering.sync(context,pose,true,performance.now()+1000)
    assert.equal(state.bursts.length,0)
    if(burst)assert.equal(burst.group.parent,null)
    gathering.clear()
    assert.equal(interior.node.children.length,0)
  }
})

test("colliders follow fresh generations and disabled snapshots without rebuilding the player",()=>{
  let reply
  const channel={state:"joined",push(){
    return {receive(kind,fn){if(kind==="ok")reply=fn;return this}}
  }}
  const context={id:"zone",channel,interior:{node:new THREE.Group()}}
  const gathering=new SurfaceGathering({querySelector:()=>null},null)
  const pose={x:0,y:0,z:0,yaw:0,pitch:0}
  const rock={id:"rock",name:"Granite",item_id:"granite",shape:"deposit",method:"cut",
    x:5,y:0,z:0,generation:0,quantity:2,collision_radius:.95}
  const snapshot=nodes=>({enabled:true,surface_revision:"zone",nodes})
  gathering.sync(context,pose,true,0)
  reply(snapshot([rock]))
  assert.deepEqual(gathering.collidersFor("zone").map(n=>n.generation),[0])
  gathering.sync(context,pose,true,3100)
  reply(snapshot([]))
  assert.deepEqual(gathering.collidersFor("zone"),[])
  gathering.sync(context,pose,true,6200)
  reply(snapshot([{...rock,generation:1}]))
  assert.deepEqual(gathering.collidersFor("zone").map(n=>n.generation),[1])
  gathering.sync(context,pose,true,9300)
  reply({enabled:false,nodes:[]})
  assert.deepEqual(gathering.collidersFor("zone"),[])
  assert.equal(context.interior.node.children.length,0)
  gathering.clear()
})

test("E and controller interaction require a target and keep the cutter trigger separate",()=>{
  const gathering=new SurfaceGathering({querySelector:()=>null},null)
  const state={enabled:true,nearest:null,busy:false}
  gathering.state=state
  let picked=0,cut=0
  gathering.gather=()=>{picked++;return true}
  gathering.press=source=>{assert.equal(source,"keyboard");cut++;return true}
  assert.equal(gathering.interact(),false)
  state.nearest={method:"hand"}
  assert.equal(gathering.interact(),true)
  assert.equal(gathering.interact("gamepad"),true)
  state.nearest={method:"cut"}
  assert.equal(gathering.interact("gamepad"),false)
  assert.equal(gathering.interact(),true)
  assert.equal(picked,2)
  assert.equal(cut,1)
})

test("resource presentation has no floating cyan locator mesh",()=>{
  const source=readFileSync(new URL("./surface_gathering.mjs",import.meta.url),"utf8")
  assert.doesNotMatch(source,/group.add\((ring|beacon)\)/)
})

test("salvage collection removes meshes and their local resources, retaining shared textures until zone clear",()=>{
  const calls=[]
  const channel={state:"joined",push(event,payload){
    const req={event,payload,handlers:{}};calls.push(req)
    return {receive(kind,fn){req.handlers[kind]=fn;return this}}
  }}
  const context={id:"zone",channel,interior:{node:new THREE.Group()}}
  const gathering=new SurfaceGathering({querySelector:()=>null},null)
  const pose={x:0,y:0,z:0,yaw:0,pitch:0}
  const node={id:"salvage",name:"Polymer scrap",item_id:"polymer_scrap",method:"hand",x:0,y:0,z:1,generation:0,quantity:2}
  gathering.sync(context,pose,true,0)
  calls[0].handlers.ok({enabled:true,surface_revision:"zone",nodes:[node]})
  const state=gathering.state,object=state.objects.get(node.id)
  assert.equal(object.children[0].userData.salvageKind,"polymer_scrap")
  let disposedGeometry=0,disposedTexture=0
  object.traverse(o=>o.geometry?.addEventListener("dispose",()=>disposedGeometry++))
  state.salvageArt.polymer.addEventListener("dispose",()=>disposedTexture++)
  gathering.sync(context,pose,true,1)
  assert.equal(gathering.interact(),true)
  const request=calls.find(c=>c.event==="gather_surface_resource")
  assert.deepEqual(request.payload,{node_id:node.id,generation:node.generation})
  request.handlers.ok({node_id:node.id,generation:node.generation,name:node.name,quantity:2})
  assert.equal(object.parent,null)
  assert.equal(state.objects.size,0)
  assert.ok(disposedGeometry>0)
  assert.equal(disposedTexture,0)
  gathering.clear()
  assert.equal(disposedTexture,1)
})

test("equipped projector is visible before research and never invokes cutter fire",()=>{
  const calls=[],projects=[],prompt={style:{},textContent:""}
  const channel={state:"joined",push(event,payload){
    const call={event,payload,handlers:{}};calls.push(call)
    return {receive(kind,handler){call.handlers[kind]=handler;return this}}
  }}
  const interior={node:new THREE.Group()},context={id:"zone",channel,interior}
  const gathering=new SurfaceGathering({querySelector:()=>prompt},()=>{},(blueprint,slot)=>{
    projects.push({id:blueprint.id,slot});return true
  })
  const pose={x:0,y:0,z:0,yaw:0,pitch:0}
  const time=performance.now()
  gathering.sync(context,pose,true,time)
  const power={slots:{primary:{item_id:"basic_cutter",ready:true,name:"Basic Cutter"},
    secondary:{item_id:"construction_projector",ready:false,projector_ready:true,name:"Construction Projector"}},
    charge_j:60000,capacity_j:60000,cost_j:6000}
  calls[0].handlers.ok({enabled:true,surface_revision:"zone",nodes:[],power,construction_blueprints:[]})
  gathering.selectSlot("secondary")
  gathering.sync(context,pose,true,time+10)
  const state=gathering.state
  assert.equal(state.projectorView.root.visible,true)
  assert.match(prompt.textContent,/Research Basic masonry/)
  assert.equal(gathering.press("mouse-left"),true)
  assert.equal(projects.length,0)
  assert.equal(gathering.trigger.held,false)
  assert.equal(state.cut,null)
  assert.equal(state.effect,null)
  state.message=""
  state.blueprints=[{id:"granite_foundation",name:"Granite foundation"},{id:"granite_wall",name:"Granite wall"}]
  gathering.sync(context,pose,true,time+20)
  assert.match(prompt.textContent,/Granite foundation.*Cycle blueprint/)
  assert.equal(gathering.cycleBlueprint(),true)
  gathering.sync(context,{...pose,yaw:.4},true,time+30)
  assert.match(prompt.textContent,/Granite wall/)
  assert.equal(gathering.press("mouse-left"),true)
  assert.deepEqual(projects,[{id:"granite_wall",slot:"secondary"}])
  gathering.sync(context,pose,false,time+40,true)
  assert.equal(state.projectorView.root.visible,true,"projector remains visible with survey active")
  gathering.selectSlot("primary")
  gathering.sync(context,pose,true,time+50)
  assert.equal(state.projectorView.root.visible,false)
  assert.equal(state.cutterView.root.visible,true)
  assert.equal(gathering.cycleBlueprint(),false)
  assert.equal(calls.some(c=>c.event==="cut_surface_resource"),false)
  gathering.clear()
  assert.equal(interior.node.children.length,0)
})
test("depleted projector remains visible but cannot request a projection",()=>{
  const projects=[],prompt={style:{},textContent:""}
  const channel={state:"joined",push(){return {receive(){return this}}}}
  const context={id:"zone",channel,interior:{node:new THREE.Group()}}
  const gathering=new SurfaceGathering({querySelector:()=>prompt},null,(...args)=>{projects.push(args);return true})
  const pose={x:0,y:0,z:0,yaw:0,pitch:0}
  const time=performance.now()
  gathering.sync(context,pose,true,time)
  Object.assign(gathering.state,{enabled:true,blueprints:[{id:"granite_wall",name:"Granite wall"}],
    power:{slots:{primary:{item_id:"construction_projector",projector_ready:false,projector_reason:"power_pack_depleted"}},
      charge_j:0,capacity_j:60000}})
  gathering.sync(context,pose,true,time+10)
  assert.equal(gathering.state.projectorView.root.visible,true)
  assert.match(prompt.textContent,/power pack depleted/)
  gathering.press("mouse-left")
  assert.equal(projects.length,0)
  gathering.clear()
})

test("drawing the projector previews an owned claim kit once, without research or automatic placement",()=>{
  const calls=[],projects=[],prompt={style:{},textContent:""}
  const channel={state:"joined",push(event,payload){
    const call={event,payload,handlers:{}};calls.push(call)
    return {receive(kind,handler){call.handlers[kind]=handler;return this}}
  }}
  const context={id:"zone",channel,interior:{node:new THREE.Group()}}
  const gathering=new SurfaceGathering({querySelector:()=>prompt},null,(blueprint,slot)=>{
    projects.push({blueprint,slot});return true
  })
  const pose={x:90,y:0,z:0,yaw:0,pitch:0},now=performance.now()
  gathering.sync(context,pose,true,now)
  const power={slots:{primary:{item_id:"construction_projector",projector_ready:true},
    secondary:{item_id:"basic_cutter",ready:true}},charge_j:60000,capacity_j:60000}
  calls[0].handlers.ok({enabled:true,surface_revision:"zone",nodes:[],power,
    territorial_claim:{owned:false,entry_id:"kit"},construction_blueprints:[]})
  gathering.sync(context,pose,true,now+1)
  assert.deepEqual(projects,[{blueprint:{id:"territorial_claim",name:"Territorial Claim",kind:"territorial_claim",entry_id:"kit"},slot:"primary"}])
  assert.equal(gathering.state.projectorView.root.visible,true)
  gathering.sync(context,pose,true,now+2)
  assert.equal(projects.length,1,"cancel does not reopen the hologram every frame")
  gathering.press("mouse-left")
  assert.equal(projects.length,2,"a deliberate press can reopen it")
  gathering.selectSlot("secondary")
  gathering.sync(context,pose,true,now+3)
  assert.equal(projects.length,2)
  gathering.selectSlot("primary")
  gathering.sync(context,pose,true,now+4)
  assert.equal(projects.length,3)
  gathering.state.claimInfo={owned:false,entry_id:null}
  gathering.sync(context,pose,true,now+5)
  assert.match(prompt.textContent,/Craft a Territorial Claim kit/)
  gathering.press("mouse-left")
  assert.equal(projects.length,3)
  gathering.state.claimInfo={owned:true,entry_id:"other-kit"}
  gathering.state.blueprints=[{id:"granite_wall",name:"Granite wall"}]
  gathering.press("mouse-left")
  assert.equal(projects.at(-1).blueprint.id,"granite_wall")
  gathering.state.claimInfo={owned:false,entry_id:"new-kit"}
  gathering.state.power={...power,charge_j:0}
  gathering.sync(context,pose,true,now+6)
  assert.equal(projects.length,4)
  assert.equal(calls.some(c=>c.event==="territorial_claim_place"),false)
  gathering.clear()
})
test("projection action uses a rising controller trigger edge rather than a held repeat",()=>{
  const gathering=new SurfaceGathering({querySelector:()=>null},null)
  let presses=0
  const action=()=>presses++
  gathering.gamepadTrigger(true,false,action)
  gathering.gamepadTrigger(true,false,action)
  assert.equal(presses,1)
  gathering.gamepadTrigger(false,false,action)
  gathering.gamepadTrigger(true,false,action)
  assert.equal(presses,2)
})
