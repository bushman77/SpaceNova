import test from "node:test"
import assert from "node:assert/strict"
import {createLocalCollision,advanceLocalPose} from "./compiled_local_collision.mjs"
import {CompiledPlayer} from "./compiled_player.mjs"
function fixture(){
  const positions=new Float32Array([
    -10,0,-10,10,0,-10,-10,0,10,
    10,0,10,-10,0,10,10,0,-10,
    2,0,-3,2,3,3,2,0,3,
    1,0,-3,1,3,3,1,0,3
  ])
  return createLocalCollision({positions,indices:new Uint32Array(Array.from({length:12},(_,i)=>i)),triangleFlags:new Uint32Array([65536,65536,65536,65537])})
}
const start={x:0,z:0,y:0,yaw:0,pitch:0}
test("local collision uses solid triangles and excludes permeable walls",()=>{
  const world=fixture()
  assert.equal(world.ground(0,0),0)
  assert.equal(world.step(.6,0,1.2,0),0)
  assert.equal(world.step(1.5,0,1.9,0),null)
  assert.equal(world.ground(11,0),null)
})
test("local walking is smooth and independent of packet cadence",()=>{
  const world=fixture(),axes={forward:1,strafe:0,turn:0}
  let pose=start
  for(let i=0;i<60;i++){
    const next=advanceLocalPose(pose,axes,1/60,world)
    assert.ok(Math.abs(next.z-pose.z+.06)<1e-9)
    pose=next
  }
  assert.ok(Math.abs(pose.z+3.6)<1e-9)
})
test("acknowledgments never rewind camera; rejected path resets to trusted pose",()=>{
  const p=new CompiledPlayer(start,fixture(),"eqg:fixture")
  p.axes={forward:1,strafe:0,turn:0}
  p.frame(1/60,true)
  const packet=p.packet(0)
  assert.equal(packet.seq,1)
  for(let i=0;i<12;i++)p.frame(1/60,true)
  const before=p.view()
  p.reply(packet,{accepted:true,seq:1})
  assert.deepEqual(p.view(),before)
  const next=p.packet(250)
  p.reply(next,{accepted:false,seq:1,pose:start})
  assert.equal(p.view().z,0)
  assert.equal(p.corrections,1)
  assert.equal(p.pending.length,0)
})

test("slow acknowledgment splits backlog and credit waits retry without rollback",()=>{
  const p=new CompiledPlayer(start,fixture(),"eqg:fixture")
  p.axes={forward:1,strafe:0,turn:0}
  p.frame(1/60,true)
  const first=p.packet(0)
  for(let i=0;i<60;i++)p.frame(1/60,true)
  const before=p.view()
  p.reply(first,{accepted:true,seq:first.seq})
  const second=p.packet(1000)
  assert.ok(second.path.length<=8)
  assert.ok(p.pending.length>0)
  p.reply(second,{accepted:false,seq:first.seq,reason:"compiled_credit_wait",pose:start})
  assert.deepEqual(p.view(),before)
  assert.equal(p.corrections,0)
  assert.equal(p.creditWaits,1)
  assert.equal(p.packet(1100),null)
  assert.equal(p.packet(1200),second)
  p.reply(second,{accepted:true,seq:second.seq})
  assert.deepEqual(p.view(),before)
  assert.ok(p.packet(1300).path.length>0)
})

test("exterior support follows verified slopes beyond sixty metres",()=>{
  const positions=new Float32Array([
    -120,-12,-120,120,12,-120,-120,-12,120,
    120,12,120,-120,-12,120,120,12,-120
  ])
  const world=createLocalCollision({positions,indices:new Uint32Array([0,1,2,3,4,5]),
    triangleFlags:new Uint32Array([65536,65536])})
  assert.equal(world.ground(80,0),8)
  assert.ok(Math.abs(world.step(80,0,80.15,0)-8.015)<1e-8)
  assert.equal(world.ground(121,0),null)
})

test("regional collision supports distant slopes and blocks real obstacles",()=>{
  const positions=new Float32Array([
    3960,500,-20,4040,508,-20,3960,500,20,
    4040,508,20,3960,500,20,4040,508,-20,
    4002,500,-10,4002,512,10,4002,500,10
  ])
  const world=createLocalCollision({positions,indices:new Uint32Array([0,1,2,3,4,5,6,7,8]),
    triangleFlags:new Uint32Array([65536,65536,65536])})
  assert.equal(world.ground(4000,0),504)
  assert.ok(Math.abs(world.step(4000,0,4000.15,0)-504.015)<1e-8)
  assert.equal(world.step(4001.6,0,4001.75,0),null)
  assert.equal(world.ground(2000,0),null)
  assert.equal(world.ground(8001,0),null)
})
test("fine and coarse collision agree at the former movement boundary",()=>{
  const positions=new Float32Array([240,0,-10,280,4,-10,240,0,10,280,4,10,240,0,10,280,4,-10])
  const world=createLocalCollision({positions,indices:new Uint32Array([0,1,2,3,4,5]),triangleFlags:new Uint32Array([65536,65536])})
  assert.ok(Math.abs(world.step(255.95,0,256.1,0)-1.61)<1e-8)
  assert.ok(Math.abs(world.step(256.25,0,256.4,0)-1.64)<1e-8)
})

test("predicted movement stops at a mineral deposit and immediately walks through once harvested",()=>{
  const p=new CompiledPlayer(start,fixture(),"eqg:fixture")
  p.resourceColliders=[{id:"granite",generation:0,x:0,z:-2,radius:.95}]
  p.axes={forward:1,strafe:0,turn:0}
  for(let i=0;i<60;i++)p.frame(1/60,true)
  assert.ok(p.pose.z>=-.75-1e-9&&p.pose.z<-.55)
  const blocked=p.pose.z
  p.axes={forward:1,strafe:-1,turn:0}
  for(let i=0;i<8;i++)p.frame(1/60,true)
  assert.ok(p.pose.x<-.1)
  assert.ok(p.pose.z<=blocked+1e-9)
  p.resourceColliders=[]
  p.axes={forward:1,strafe:0,turn:0}
  for(let i=0;i<60;i++)p.frame(1/60,true)
  assert.ok(p.pose.z<-2)
})
