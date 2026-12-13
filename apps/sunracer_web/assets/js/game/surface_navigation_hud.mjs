// Read-only planetary navigation. Never shares the space minimap's click
// navigation, or transmits position/heading to the server.
import {terrainSample, terrainCompatible, TERRAIN_COVERAGE_HALF_M} from "./earth_terrain.mjs"
import {SurfaceAtlas, shuttleDirection} from "./surface_atlas.mjs"
import {compiledSurfaceId} from "./compiled_surface_state.mjs"

export const MAP_RADIUS_M = 1000
const SIZE = 220
const COMPASS_WIDTH = 360
const COMPASS_HEIGHT = 56
const DIRECTIONS = ["N","NE","E","SE","S","SW","W","NW"]
const wrap = degrees => ((degrees % 360)+360)%360
const radians = degrees => degrees*Math.PI/180

export function surfaceHeading(yaw) {
  return Number.isFinite(yaw) ? wrap(yaw*180/Math.PI) : null
}

export function compassTicks(yaw, span=120) {
  const heading=surfaceHeading(yaw)
  if(heading===null || !Number.isFinite(span) || span<30 || span>180) return []
  const ticks=[]
  for(let d=Math.ceil((heading-span/2)/15)*15;d<=heading+span/2;d+=15){
    const bearing=wrap(d)
    ticks.push({bearing, fraction:.5+(d-heading)/span,
      label:bearing%45===0?DIRECTIONS[bearing/45]:null})
  }
  return ticks
}

export function mapPoint(x,z,pose,radius=MAP_RADIUS_M,size=SIZE) {
  if(![x,z,pose?.x,pose?.z,radius,size].every(Number.isFinite)||radius<=0||size<=0)return null
  return {x:size/2+(x-pose.x)*size/(2*radius),y:size/2+(z-pose.z)*size/(2*radius)}
}

export function surfaceNavigationPose(client) {
  const pose=client?.stationPosition
  if(client?.docked!==true || client.channel?.state!=="joined" ||
      client.navComputer?.isOpen || pose?.room_id!=="earth_surface" ||
      client.dockedStationId!=="sol:surface:earth:arrival_site" ||
      !terrainCompatible(pose) ||
      ![pose.x,pose.z,pose.yaw].every(Number.isFinite) ||
      Math.abs(pose.x)>TERRAIN_COVERAGE_HALF_M || Math.abs(pose.z)>TERRAIN_COVERAGE_HALF_M) return null
  const id=compiledSurfaceId(pose)
  const local=id&&client.compiledPlayer?.id===id?client.compiledPlayer.view():null
  return local?{...pose,x:local.x,z:local.z,yaw:local.yaw}:pose
}

// A single 320x320 raster of the verified local 16 km coverage, 50 m per
// sample. Cache once per client; map pan is just a clipped image draw.
// Missing coverage is never filled with invented heights or a water mask.
export function buildRelief(ctx,side=320,sample=terrainSample) {
  const step=TERRAIN_COVERAGE_HALF_M*2/side
  const heights=new Float32Array(side*side)
  heights.fill(NaN)
  let lo=Infinity,hi=-Infinity
  for(let j=0;j<side;j++)for(let i=0;i<side;i++){
    const h=sample(-TERRAIN_COVERAGE_HALF_M+(i+.5)*step,
      -TERRAIN_COVERAGE_HALF_M+(j+.5)*step)
    if(Number.isFinite(h)){heights[j*side+i]=h;lo=Math.min(lo,h);hi=Math.max(hi,h)}
  }
  const image=ctx.createImageData(side,side)
  for(let j=0;j<side;j++)for(let i=0;i<side;i++){
    const k=j*side+i,h=heights[k]
    if(!Number.isFinite(h))continue
    const west=heights[j*side+Math.max(0,i-1)]
    const north=heights[Math.max(0,j-1)*side+i]
    const shade=Math.max(-35,Math.min(35,((Number.isFinite(west)?west-h:0)+
      (Number.isFinite(north)?north-h:0))*0.7))
    const band=Math.max(0,Math.min(1,(h-lo)/Math.max(1,hi-lo)))
    image.data.set([Math.max(0,Math.min(255,35+115*band+shade)),
      Math.max(0,Math.min(255,78+91*band+shade)),
      Math.max(0,Math.min(255,51+90*band+shade)),255],k*4)
  }
  ctx.putImageData(image,0,0)
}

function canvas(doc,w,h,label) {
  const element=doc.createElement("canvas")
  element.width=w*2;element.height=h*2
  element.style.cssText="display:block;width:"+w+"px;max-width:100%;height:auto"
  element.setAttribute("role","img")
  element.setAttribute("aria-label",label)
  return element
}

export class SurfaceNavigationHud {
  constructor(root, {onOpen=()=>{},onClose=()=>{},getChannel=()=>null,stream=null}={}) {
    this.root=root
    const doc=root.ownerDocument
    this.compass=canvas(doc,COMPASS_WIDTH,COMPASS_HEIGHT,"Surface compass")
    this.compass.className="surface-hud-compass"
    this.compass.style.cssText+=";position:absolute;top:10%;left:50%;transform:translateX(-50%);width:min(360px,70%);z-index:95;pointer-events:none"
    this.panel=doc.createElement("section")
    this.panel.className="surface-hud-map"
    this.panel.style.cssText="position:absolute;left:16px;top:19%;width:min(220px,34%);z-index:95;pointer-events:none;background:rgba(2,8,20,.85);border:1px solid #638e81;border-radius:6px;color:#d1fae5;font:11px monospace;padding:5px;box-sizing:content-box"
    this.map=canvas(doc,SIZE,SIZE,"North-up local surface relief map")
    this.caption=doc.createElement("div")
    this.caption.style.cssText="padding:3px 2px;line-height:1.5;overflow-wrap:anywhere"
    this.openButton=doc.createElement("button")
    this.openButton.type="button"
    this.openButton.style.cssText="display:block;width:100%;padding:0;border:0;background:none;color:inherit;cursor:pointer;pointer-events:auto;text-align:left;font:inherit"
    this.openButton.setAttribute("aria-label","Open planetary surface atlas")
    this.openButton.title="Open planetary surface atlas (release mouse with Esc first)"
    this.openButton.append(this.map,this.caption)
    this.panel.append(this.openButton)
    root.append(this.compass,this.panel)
    this.compassCtx=this.compass.getContext("2d")
    this.mapCtx=this.map.getContext("2d")
    this.relief=doc.createElement("canvas")
    this.relief.width=this.relief.height=320
    this.reliefCtx=this.relief.getContext("2d")
    this.atlas=new SurfaceAtlas(root,this.relief,{onOpen,onClose,getChannel,stream})
    this.openButton.addEventListener("click",()=>{if(this.pose&&this.ready)this.atlas.open(this.pose)})
    this.lastDraw=-Infinity
    this.ready=false
    this.setVisible(false)
  }
  setVisible(visible) {
    // Explicit display rather than hidden attribute: canvas display:block
    // must never override hidden when returning to orbit.
    this.compass.style.display=visible?"block":"none"
    this.panel.style.display=visible?"block":"none"
    if(!visible)this.lastDraw=-Infinity
  }
  draw(client,time) {
    const pose=surfaceNavigationPose(client)
    this.pose=pose
    const visible=Boolean(pose&&this.compassCtx&&this.mapCtx&&this.reliefCtx)
    if(!visible)this.atlas.close(false)
    if(visible){
      if(client.surfaceStructureBoxes!==this.lastFacilityBoxes){
        this.lastFacilityBoxes=client.surfaceStructureBoxes
        this.atlas.setFacilities(this.lastFacilityBoxes)
      }
      if(this.atlas.isOpen)this.atlas.update(pose,time)
    }
    this.setVisible(visible)
    if(!visible||time-this.lastDraw<100)return
    this.lastDraw=time
    if(!this.ready){buildRelief(this.reliefCtx);this.ready=true}
    this.drawCompass(pose.yaw)
    this.drawMap(pose)
  }
  drawCompass(yaw) {
    const c=this.compassCtx,w=COMPASS_WIDTH,h=COMPASS_HEIGHT
    c.setTransform(2,0,0,2,0,0)
    c.clearRect(0,0,w,h)
    c.fillStyle="rgba(2,8,20,.82)";c.fillRect(0,0,w,h)
    c.strokeStyle="#638e81";c.strokeRect(.5,.5,w-1,h-1)
    c.textAlign="center";c.font="bold 12px monospace"
    for(const tick of compassTicks(yaw)){
      const x=tick.fraction*w
      c.strokeStyle=tick.label?"#cdece3":"#73958f"
      c.beginPath();c.moveTo(x,21);c.lineTo(x,tick.label?30:26);c.stroke()
      if(tick.label){c.fillStyle="#d1fae5";c.fillText(tick.label,x,17)}
    }
    c.fillStyle="#f5d77a"
    c.beginPath();c.moveTo(w/2-5,31);c.lineTo(w/2+5,31);c.lineTo(w/2,37);c.closePath();c.fill()
    const degrees=Math.round(surfaceHeading(yaw))%360
    c.fillText(String(degrees).padStart(3,"0")+"°",w/2,50)
  }
  drawMap(pose) {
    const c=this.mapCtx,s=SIZE,r=MAP_RADIUS_M
    c.setTransform(2,0,0,2,0,0)
    c.clearRect(0,0,s,s)
    c.fillStyle="#101827";c.fillRect(0,0,s,s)
    const corner=mapPoint(-TERRAIN_COVERAGE_HALF_M,-TERRAIN_COVERAGE_HALF_M,pose)
    const extent=TERRAIN_COVERAGE_HALF_M*2*s/(r*2)
    c.save();c.beginPath();c.rect(0,0,s,s);c.clip()
    c.imageSmoothingEnabled=true
    c.drawImage(this.relief,corner.x,corner.y,extent,extent)
    c.strokeStyle="rgba(230,244,235,.18)";c.lineWidth=1
    for(let m=Math.ceil((pose.x-r)/500)*500;m<=pose.x+r;m+=500){
      const p=mapPoint(m,pose.z,pose)
      c.beginPath();c.moveTo(p.x,0);c.lineTo(p.x,s);c.stroke()
    }
    for(let m=Math.ceil((pose.z-r)/500)*500;m<=pose.z+r;m+=500){
      const p=mapPoint(pose.x,m,pose)
      c.beginPath();c.moveTo(0,p.y);c.lineTo(s,p.y);c.stroke()
    }
    const pad=mapPoint(0,0,pose)
    if(pad.x>=0&&pad.x<=s&&pad.y>=0&&pad.y<=s){
      c.fillStyle="#f5d77a";c.fillRect(pad.x-3,pad.y-3,6,6)
      c.font="10px monospace";c.textAlign=pad.x>s-70?"right":"left"
      c.fillText("Arrival pad",pad.x+(pad.x>s-70?-6:6),pad.y-5)
    }
    c.restore()
    c.strokeStyle="#a9c9bc";c.strokeRect(.5,.5,s-1,s-1)
    c.fillStyle="#f5f7ed";c.font="bold 12px monospace";c.textAlign="center"
    c.fillText("N",s/2,14)
    c.save();c.translate(s/2,s/2);c.rotate(radians(surfaceHeading(pose.yaw)))
    c.beginPath();c.moveTo(0,-10);c.lineTo(6,7);c.lineTo(0,4);c.lineTo(-6,7);c.closePath()
    c.fillStyle="#fff";c.fill();c.strokeStyle="#152434";c.lineWidth=1.5;c.stroke();c.restore()
    const scale=500*s/(2*r)
    c.fillStyle="#f5f7ed";c.fillRect(8,s-14,scale,2)
    c.font="10px monospace";c.textAlign="left";c.fillText("500 m",8,s-18)
    const home=shuttleDirection(pose)
    this.caption.textContent="E "+Math.round(pose.x)+" m · N "+Math.round(-pose.z)+" m | Shuttle "+(home.distance/1000).toFixed(2)+" km "+home.bearingText+" · Click for atlas"
  }
}
