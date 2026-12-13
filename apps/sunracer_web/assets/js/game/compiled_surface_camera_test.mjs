import test from "node:test"
import assert from "node:assert/strict"
import {smoothCompiledPose,CompiledPosePlayback} from "./compiled_surface_camera.mjs"
const start={x:0,z:8,y:0,yaw:0,pitch:0}
test("ordinary compiled movement and elevation interpolate without overshoot",()=>{
  const target={...start,x:.36,y:.052}
  let pose=smoothCompiledPose(start,target,16)
  assert.ok(pose.x>0&&pose.x<target.x);assert.ok(pose.y>0&&pose.y<target.y)
  for(let i=0;i<60;i++)pose=smoothCompiledPose(pose,target,16)
  assert.ok(Math.abs(pose.x-target.x)<1e-6);assert.ok(Math.abs(pose.y-target.y)<1e-6)
})
test("large corrections snap and shortest yaw path is preserved",()=>{
  const target={...start,x:2}
  assert.deepEqual(smoothCompiledPose(start,target,16),target)
  assert.deepEqual(smoothCompiledPose(null,start,16),start)
  const pose=smoothCompiledPose({...start,yaw:Math.PI-.01},{...start,yaw:-Math.PI+.01},16)
  assert.ok(pose.yaw>Math.PI-.01&&pose.yaw<Math.PI+.01)
})
test("smoothing is independent of render frame rate over equal elapsed time",()=>{
  const target={...start,x:.36,y:.052}
  let a=start,b=start
  for(let i=0;i<10;i++)a=smoothCompiledPose(a,target,10)
  for(let i=0;i<5;i++)b=smoothCompiledPose(b,target,20)
  assert.ok(Math.abs(a.x-b.x)<1e-12);assert.ok(Math.abs(a.y-b.y)<1e-12)
})

test("timed playback keeps velocity constant over regular 300ms snapshot gaps",()=>{
  const p=new CompiledPosePlayback()
  p.receive(start,0)
  p.receive({...start,x:1.08},300)
  p.receive({...start,x:2.16},600)
  const a=p.sample(650),b=p.sample(700),c=p.sample(750)
  assert.ok(b.x>a.x&&c.x>b.x)
  assert.ok(Math.abs((b.x-a.x)-(c.x-b.x))<1e-9)
  assert.ok(p.sample(2000).x<=2.16)
})
test("identical updates don't repeatedly restart playback and large corrections snap",()=>{
  const p=new CompiledPosePlayback()
  p.receive(start,0)
  p.receive({...start,x:.36},100)
  p.receive({...start,x:.36},120)
  assert.equal(p.started,100)
  assert.equal(p.sample(300).x,.36)
  p.receive({...start,x:30},400)
  assert.equal(p.sample(400).x,30)
})
