import test from "node:test"
import assert from "node:assert/strict"
import {PITCH,graniteCost,storey} from "./storeys.mjs"
import {claimBounds} from "./territorial_claim.mjs"
import {tileBounds} from "./construction_grid.mjs"
import {withEquipmentCollision,validateEquipmentSnapshot} from "./equipment_snapshot_collision.mjs"
import {piecePose} from "./granite_pieces.mjs"
import {CompiledPlayer} from "./compiled_player.mjs"
import {nearestClaimDoor} from "./ground_interaction.mjs"
import {demolitionPayload} from "./construction_demolition.mjs"

const terrain={ground:()=>0,step:()=>0,clearBox:()=>true}
const deck={id:"granite_deck",shape:"deck",socket:"roof",size_m:[2,.16,2],granite:8}
const flight={id:"granite_flight",shape:"flight",socket:"flight",size_m:[2,PITCH,2],granite:10}
function tower(){
  const row={id:"tower",kind:"territorial_claim",owned:true,x:90,y:0,z:0,yaw:0,height_m:1.2,
    bounds:{min_x:89.6,max_x:90.4,min_z:-.4,max_z:.4},territory:claimBounds(90,0),
    foundation:{bounds:tileBounds(90,0),top_y:.15,thickness_m:2},foundation_tiles:[],pieces:[]}
  for(let i=1;i<=2;i++)for(let j=-1;j<=1;j++){
    const x=90+i*2,z=j*2,bounds=tileBounds(x,z)
    row.foundation_tiles.push({i,j,bounds,top_y:.15,thickness_m:2})
    const stairs=i===1&&j===0
    for(let level=0;level<7;level++){
      const blueprint=stairs?flight:deck
      row.pieces.push({i,j,x,z,bounds,level,y:.15+level*PITCH+(stairs?0:2.4),
        socket:blueprint.socket,height:blueprint.size_m[1],yaw:0,dx:0,dz:-1,solid:[],blueprint})
    }
  }
  return row
}
function world(row){
  return withEquipmentCollision(terrain,validateEquipmentSnapshot({
    surface_revision:"r",protected_bounds:[],instances:[row]},"r"))
}

test("walk seven flights, reload at the summit and descend on the same stairs",()=>{
  const row=tower(),w=world(row)
  let player=new CompiledPlayer({x:92,z:2,yaw:0},w,"r")
  function travel(yaw,frames){
    player.pose.yaw=yaw
    player.axes={forward:1,turn:0,strafe:0}
    for(let i=0;i<frames;i++){
      player.frame(.125/3.6,true)
      const packet=player.packet(i*200+player.seq*1000)
      if(packet)player.reply(packet,{seq:packet.seq,accepted:true})
    }
  }
  for(let n=1;n<=7;n++){
    travel(0,32)
    assert.ok(Math.abs(player.pose.y-.15-n*PITCH)<1e-6)
    travel(Math.PI/2,16);travel(Math.PI,32);travel(-Math.PI/2,16)
    assert.equal(storey(row,player.pose),n)
  }
  player=new CompiledPlayer({x:92,z:2,yaw:0,elevation_m:18.07},w,"r")
  assert.equal(storey(row,player.pose),7)
  for(let n=6;n>=0;n--){
    travel(Math.PI/2,16);travel(0,32);travel(-Math.PI/2,16);travel(Math.PI,32)
    assert.ok(Math.abs(player.pose.y-.15-n*PITCH)<1e-6)
  }
  assert.equal(w.step(94.95,0,95.1,0,18.07),null)
  assert.throws(()=>world({...row,pieces:row.pieces.filter(p=>!(p.socket==="flight"&&p.level===4))}))
  assert.throws(()=>world({...row,pieces:[...row.pieces,{...row.pieces[0],level:8}]}))
})

test("projector prices the next flight and requires a deck landing and an open shaft",()=>{
  const row=tower(),pilot={x:94,z:2,y:.15+6*PITCH}
  row.pieces=row.pieces.filter(p=>!(p.level===6&&p.socket==="flight"))
  const proposal={x:92,z:0,yaw:0,level:6}
  assert.equal(graniteCost(deck,6),20)
  assert.equal(graniteCost(flight,6),22)
  assert.equal(piecePose(flight,row,proposal,pilot,terrain).y,pilot.y)
  for(const level of [7,8,-1])assert.equal(piecePose(flight,row,{...proposal,level},pilot,terrain),null)
  row.pieces=row.pieces.filter(p=>!(p.i===1&&p.j===-1&&p.level===6))
  assert.equal(piecePose(flight,row,proposal,pilot,terrain),null)
})

test("upper door interaction, collision and demolition select only the active storey",()=>{
  const row=tower()
  const bounds={min_x:93,max_x:95,min_z:-1,max_z:-.8}
  for(const level of [0,7])row.pieces.push({x:94,z:-.9,i:2,j:0,y:.15+level*PITCH,level,
    bounds,height:2.4,yaw:0,dx:0,dz:-1,socket:"edge0",blueprint:{shape:"doorway"},
    open:level===0,solid:level?[bounds]:[{...bounds,max_x:93.4},{...bounds,min_x:94.6}]})
  const w=world(row),pose={x:94,z:0,y:18.07,yaw:0}
  assert.equal(w.step(94,-.4,94,-.55,pose.y),null)
  assert.equal(w.step(94,-.4,94,-.55,.15),.15)
  const door=nearestClaimDoor(pose,w.territories)
  assert.equal(door.level,7)
  assert.equal(door.open,false)
  assert.equal(demolitionPayload({...door,kind:door.socket},"primary").level,7)
})

test("a flight starting on storey two leaves the room below walkable",()=>{
  const row=tower()
  row.pieces=row.pieces.filter(p=>p.socket!=="flight"||p.level>0)
  row.pieces.push({...row.pieces.find(p=>p.socket==="roof"&&p.level===0),
    i:1,j:0,x:92,z:0,bounds:tileBounds(92,0)})
  const w=world(row)
  assert.equal(w.step(92,.1,92,0,.15),.15)
  assert.ok(Math.abs(w.step(92,.1,92,0,.15+PITCH*1.45)-(.15+PITCH*1.5))<1e-6)
})
