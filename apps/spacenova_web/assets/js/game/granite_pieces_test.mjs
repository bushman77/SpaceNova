import test from "node:test"
import assert from "node:assert/strict"
import {Box3,Vector3} from "three"
import {readFileSync} from "node:fs"
import {graniteModel,piecePose} from "./granite_pieces.mjs"
import {demolitionTarget} from "./construction_demolition.mjs"
import {withEquipmentCollision,validateEquipmentSnapshot} from "./equipment_snapshot_collision.mjs"
import {claimBounds} from "./territorial_claim.mjs"
import {tileBounds} from "./construction_grid.mjs"

const source=readFileSync(new URL("../../../../core/lib/core/world/construction_blueprints.ex",import.meta.url),"utf8")
const blueprints=Array.from(source.matchAll(/size_m: (\[[^\]]+\]),\s+shape: "([^"]+)", group: "[^"]+", socket: "([^"]+)"/g),
  ([,size,shape,socket])=>({size_m:JSON.parse(size),shape,socket}))
const design=shape=>blueprints.find(b=>b.shape===shape)
const terrain={ground:()=>0,step:()=>0,clearBox:()=>true}
const row={id:"c",kind:"territorial_claim",owned:true,x:90,y:0,z:0,yaw:0,height_m:1.2,territory:claimBounds(90,0),
  bounds:{min_x:89.6,max_x:90.4,min_z:-.4,max_z:.4},
  foundation:{bounds:tileBounds(90,0),top_y:1,thickness_m:2},
  foundation_tiles:[{bounds:tileBounds(92,0),top_y:1,thickness_m:2,i:1,j:0}]}
function world(pieces){
  const data=validateEquipmentSnapshot({surface_revision:"r",protected_bounds:[],instances:[{...row,pieces}]},"r")
  return withEquipmentCollision(terrain,data)
}
const pilot={x:92,y:0,z:2.5,pitch:0,yaw:0}
const place=(s,pieces=[],yaw=Math.PI)=>piecePose(design(s),{...row,pieces},{x:92,z:0,yaw},pilot,terrain)
test("all researched granite pieces fit their declared envelope as projections and buildings",()=>{
  assert.equal(blueprints.length,20)
  for(const b of blueprints)for(const preview of [true,false]){
    const {model,material}=graniteModel(b,preview)
    const box=new Box3().setFromObject(model),size=box.getSize(new Vector3()).toArray()
    assert.equal(material.transparent,preview)
    assert.ok(size.every((v,i)=>Math.abs(v-b.size_m[i])<1e-5)&&Math.abs(box.min.y)<1e-5,b.shape)
  }
})
test("edge slots reject duplicates, leave doorways open and carry roofs",()=>{
  const pose=place("doorway")
  assert.equal(pose.socket,"edge2")
  const bounds={min_x:91,max_x:93,min_z:.8,max_z:1}
  const door={...pose,i:1,j:0,dx:0,dz:1,height:2.4,blueprint:design("doorway"),bounds,
    solid:[{...bounds,max_x:91.4},{...bounds,min_x:92.6}]}
  assert.equal(place("wall",[door]),null)
  assert.equal(place("pitched_roof"),null)
  assert.equal(place("pitched_roof",[door]).y,3.4)
  const w=world([door])
  assert.equal(w.step(92,.95,92,.83),1)
  assert.equal(w.step(91.5,.95,91.5,.83),null)
  assert.equal(demolitionTarget(pilot,w).kind,"edge2")
  assert.throws(()=>world([door,door]))
})
test("stairs and ramps climb to a supported neighbour, and reject a reversed approach",()=>{
  for(const shape of ["stairs","ramp"]){
    const b=design(shape),make=yaw=>piecePose(b,row,{x:92,z:2,yaw},{x:94,z:2},terrain)
    assert.equal(make(Math.PI),null)
    const p=make(0)
    assert.equal(p.scale,.5)
    const w=world([{...p,i:1,j:1,dx:0,dz:-1,height:1,blueprint:b,bounds:tileBounds(92,2),solid:[]}])
    for(let k=0;k<17;k++)assert.ok(Number.isFinite(w.step(92,3-k/8,92,3-(k+1)/8)))
    assert.equal(w.ground(92,2),.5)
  }
})

test("a wall uses the projector survey and confirmation before saving the selected socket",async()=>{
  const {EquipmentGhost}=await import("./equipment_ghost.mjs")
  const {Group}=await import("three")
  const ghost=Object.create(EquipmentGhost.prototype)
  const blueprint={...design("wall"),name:"Granite wall",id:"granite_wall",granite:4}
  const descriptor={blueprint,surface_revision:"r",collision:{size_m:blueprint.size_m},
    claim_anchor:{id:"c",x:90,z:0},granite_held:4,can_confirm:false}
  const calls=[],channel={push(event,data){
    calls.push({event,data})
    const result={
      construction_descriptor:descriptor,
      construction_survey:{...descriptor,can_confirm:true,claim_id:"c",status:"claim_piece",granite_cost:4,pose:{socket:"edge0",y:1}},
      construction_place:{id:"c",owned:true,pieces:[{socket:"edge0",i:1,j:0,blueprint}]}
    }[event]
    return {receive(key,cb){if(key==="ok")cb(result);return this}}
  }}
  const ctx={id:"r",channel,pose:{...pilot,pitch:0},world:world([]),interior:{node:new Group()}}
  let refresh=0
  Object.assign(ghost,{context:()=>ctx,generation:0,panel:{},status:{},survey:{},confirm:{},rotate:{},onClaimPlaced:()=>refresh++})
  await ghost.startConstruction(blueprint,"secondary")
  assert.equal(ghost.active.pose.socket,"edge0")
  assert.equal(ghost.active.group.position.z,-.9)
  await ghost.toolAction()
  assert.equal(ghost.active.approved,true)
  assert.equal(calls.length,2)
  await ghost.toolAction()
  assert.equal(calls[2].event,"construction_place")
  assert.equal(calls[2].data.blueprint_id,"granite_wall")
  assert.equal(calls[2].data.claim_id,"c")
  assert.equal(refresh,1)
  ghost.cancel()
})

test("a roof snaps overhead across continuous foundations with opposing supports",async()=>{
  const {gridAim,snapGrid}=await import("./construction_grid.mjs")
  const blueprint=design("flat_roof")
  const supports=[-1,2].map(i=>({i,j:0,socket:"edge0",blueprint:design("wall")}))
  const claim={...row,foundation_tiles:[{i:-1,j:0},{i:1,j:0},{i:2,j:0}],pieces:supports}
  const viewer={x:90,y:1,z:.85,yaw:0,pitch:Math.PI/4}
  const aim=gridAim(viewer,terrain,{x:90,z:-2,yaw:0},3.4)
  const proposal=snapGrid({blueprint,claim_anchor:row},aim,{territories:[claim]})
  assert.equal(proposal.z,0)
  const preview=r=>piecePose(blueprint,r,proposal,viewer,terrain)
  assert.equal(preview(claim).y,3.4)
  assert.equal(preview({...claim,pieces:supports.slice(1)}),null)
  assert.equal(preview({...claim,foundation_tiles:[{i:-1,j:0},{i:2,j:0}]}),null)
  assert.equal(preview({...claim,pieces:[...supports,{i:0,j:0,socket:"roof"}]}),null)
})

test("a granite door is accessible from both sides and only blocks the opening when closed",async()=>{
  const {nearestClaimDoor}=await import("./ground_interaction.mjs")
  const bounds={min_x:91,max_x:93,min_z:.8,max_z:1}
  const closed={...place("doorway"),i:1,j:0,dx:0,dz:1,height:2.4,blueprint:design("doorway"),
    open:false,bounds,solid:[bounds]}
  const w=world([closed])
  assert.equal(w.step(92,1.4,92,1.2),null)
  assert.throws(()=>world([{...closed,open:true}]),/door collision/)
  const find=pose=>nearestClaimDoor(pose,w.territories)
  assert.deepEqual(find(pilot),{claim_id:"c",i:1,j:0,socket:"edge2",open:false})
  assert.deepEqual(find({...pilot,z:0,yaw:Math.PI}),find(pilot))
  assert.equal(find({...pilot,yaw:Math.PI}),null)
  assert.equal(find({...pilot,z:4}),null)
  assert.equal(nearestClaimDoor(pilot,[{...w.territories[0],owned:false}]),null)
  const {Raycaster}=await import("three")
  for(const open of [false,true]){
    const {model}=graniteModel(closed.blueprint,false,open)
    model.updateMatrixWorld(true)
    const ray=new Raycaster(new Vector3(0,1,1),new Vector3(0,0,-1))
    assert.equal(ray.intersectObject(model).length===0,open)
  }
})

test("projector boundaries toggle without reloading the world or disposing shared stone early",async()=>{
  const {SurfaceEquipmentInstances}=await import("./surface_equipment_instances.mjs")
  const {Group}=await import("three")
  const equipment=new SurfaceEquipmentInstances()
  const channel={push:()=>({receive(key,cb){
    if(key==="ok")cb({surface_revision:"r",protected_bounds:[],instances:[row]})
    return this
  }})}
  const context={id:"r",world:terrain,interior:{node:new Group()},channel}
  equipment.sync(context,true)
  equipment.sync(context,false)
  await new Promise(resolve=>setImmediate(resolve))
  const s=equipment.state
  assert.ok(s.world,s.status)
  assert.equal(s.boundaries.visible,false)
  assert.equal(equipment.sync(context,true),s.world)
  assert.equal(s.boundaries.visible,true)
  assert.equal(equipment.sync(context,false),s.world)
  assert.equal(s.boundaries.visible,false)
  const stone=s.models.get("foundation:c:0:0:0").material
  assert.equal(stone,s.models.get("foundation:c:1:0:0").material)
  assert.ok(stone.map&&stone.bumpMap)
  let disposed=0
  stone.map.addEventListener("dispose",()=>disposed++)
  equipment.clear()
  assert.equal(disposed,1)
})
