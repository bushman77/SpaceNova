import {advanceLocalPose,wrap} from "./compiled_local_collision.mjs"
import {clearResourceStep} from "./resource_collision.mjs"
const idle=()=>({forward:0,strafe:0,turn:0})
export class CompiledPlayer {
  constructor(pose,world,id){
    this.world=world;this.id=id;this.seq=0;this.pending=[];this.flight=null;this.lastSent=-Infinity;this.corrections=0;this.sent=0;this.acked=0;this.axes=idle();this.creditWaits=0;this.lastReason=null
    this.resourceColliders=[]
    // Keep world identity stable as resource snapshots change. Movement and
    // pending-path compression both check the current spawned deposits.
    this.motionWorld={ground:world.ground,step:(x,z,nx,nz,y)=>
      clearResourceStep(this.resourceColliders,x,z,nx,nz)?world.step(x,z,nx,nz,y):null}
    this.seq=Number.isSafeInteger(pose.compiled_seq)?pose.compiled_seq:0
    this.reset(pose)
  }
  reset(p){
    const y=this.world.ground(p.x,p.z,p.elevation_m??p.walk_y??p.y)
    if(y===null)throw Error("compiled spawn has no local support")
    this.pose={x:p.x,z:p.z,y,yaw:p.yaw,pitch:p.pitch??0}
    this.visualY=y;this.pending=[];this.flight=null;this.retry=null;this.dirty=false
  }
  look({delta_yaw,delta_pitch}){
    this.pose.yaw=wrap(this.pose.yaw+delta_yaw)
    const limit=89*Math.PI/180
    this.pose.pitch=Math.max(-limit,Math.min(limit,this.pose.pitch+delta_pitch))
    this.dirty=true
  }
  record(x,z){
    const n=this.pending.length
    if(n>=2){
      const [ax,az]=this.pending[n-2], [bx,bz]=this.pending[n-1]
      const ux=bx-ax,uz=bz-az,vx=x-bx,vz=z-bz
      // Merge only forward collinear segments with a locally verified sweep.
      // Keep turns and wall slides as separate validation samples.
      if(ux*vx+uz*vz>0&&Math.abs(ux*vz-uz*vx)<1e-9&&
        Math.hypot(x-ax,z-az)<=.18&&this.motionWorld.step(ax,az,x,z,this.pose.y)!==null){
        this.pending[n-1]=[x,z];return
      }
    }
    this.pending.push([x,z])
  }
  frame(dt,active){
    if(!active||this.pending.length>=120)return
    const prior=this.pose
    this.pose=advanceLocalPose(prior,this.axes,dt,this.motionWorld,(x,z)=>this.record(x,z))
    if(this.pose.yaw!==prior.yaw||this.pose.x!==prior.x||this.pose.z!==prior.z)this.dirty=true
    // Small overlaps in the static archive (road/ground) must not bounce the eye.
    this.visualY+=(this.pose.y-this.visualY)*(1-Math.exp(-Math.max(0,Math.min(.05,dt))/.06))
  }
  view(){return {...this.pose,y:this.visualY}}
  packet(now){
    if(this.flight||now-this.lastSent<100)return null
    if(this.retry){
      if(now-this.lastSent<200)return null
      const packet=this.retry;this.retry=null;this.flight=packet;this.lastSent=now;this.sent++;return packet
    }
    if(!this.dirty&&!this.pending.length)return null
    // At most eight <= .18 m segments: never accumulate a packet larger
    // than the server's bounded movement-credit capacity.
    const packet={mode:"compiled_pose_v1",zone:this.id,seq:++this.seq,path:this.pending.splice(0,8),yaw:this.pose.yaw,pitch:this.pose.pitch}
    this.flight=packet;this.dirty=this.pending.length>0;this.lastSent=now;this.sent++
    return packet
  }
  reply(packet,response){
    if(this.flight!==packet)return
    this.flight=null
    if(response?.seq===packet.seq&&response.accepted===true){this.acked++;return}
    this.lastReason=response?.reason||"unknown"
    if(response?.reason==="compiled_credit_wait"&&response.seq<packet.seq){
      this.creditWaits++;this.retry=packet;return
    }
    if(response?.pose){this.corrections++;this.seq=Math.max(this.seq,response.seq||0);this.reset(response.pose);return}
    // Unknown result: don't guess which path the server accepted.
    this.failed=true
  }
}
