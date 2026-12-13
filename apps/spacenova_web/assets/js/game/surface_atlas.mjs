// Local Earth atlas: presentation only, shares the minimap relief raster.
// Coordinates follow Core.World.EarthArrival and StationAttendants.
import {TERRAIN_COVERAGE_HALF_M as HALF} from "./earth_terrain.mjs"
import {globalView,globalPan,globalZoom,globalPoint,localToGeo,globalKeys,buildGlobalRelief,ARRIVAL_GEO,geographicRasterRects,geographicLocalRelief,WORLD_BOUNDS,geoToLocal} from "./global_surface_atlas.mjs"
import {atlasFacilities} from "./surface_atlas_facilities.mjs"

export const SHUTTLE = Object.freeze({x:0,z:0,name:"Earth Shuttle / Return to orbit"})
export const ATLAS_MIN_SPAN=1000
export const ATLAS_MAX_SPAN=HALF*2
const clamp=(v,min,max)=>Math.max(min,Math.min(max,v))
export function shuttleDirection(pose) {
  const dx=SHUTTLE.x-pose.x,dz=SHUTTLE.z-pose.z
  const distance=Math.hypot(dx,dz)
  const bearing=distance===0?null:((Math.atan2(dx,-dz)*180/Math.PI)%360+360)%360
  return {distance,bearing,bearingText:bearing===null?"HERE":String(Math.round(bearing)%360).padStart(3,"0")+"°"}
}
export function atlasView(x,z,span) {
  const s=clamp(Number.isFinite(span)?span:ATLAS_MAX_SPAN,ATLAS_MIN_SPAN,ATLAS_MAX_SPAN)
  // Local map may pan at every zoom, but only 5% of each axis may
  // extend beyond verified local coverage. World mode has its own bounds.
  const limit=HALF-s/2+s*.05
  const center=value=>clamp(Number.isFinite(value)?value:0,-limit,limit) || 0
  return {x:center(x),z:center(z),span:s}
}
export function atlasPoint(view,x,z,size) {
  return {x:(.5+(x-view.x)/view.span)*size,y:(.5+(z-view.z)/view.span)*size}
}
export function atlasWorld(view,x,y,size) {
  return {x:view.x+(x/size-.5)*view.span,z:view.z+(y/size-.5)*view.span}
}
export function atlasZoom(view,factor,fx=.5,fy=.5) {
  const span=clamp(view.span*factor,ATLAS_MIN_SPAN,ATLAS_MAX_SPAN)
  return atlasView(view.x+(fx-.5)*(view.span-span),view.z+(fy-.5)*(view.span-span),span)
}
export function atlasPan(view,dx,dy,size) {
  return atlasView(view.x-dx*view.span/size,view.z-dy*view.span/size,view.span)
}
const SIZE=960, HEIGHT=480
const localSpan=metres=>metres/(111195*Math.cos(ARRIVAL_GEO.lat*Math.PI/180))

export class SurfaceAtlas {
  constructor(root,relief,{onOpen=()=>{},onClose=()=>{},getChannel=()=>null,stream=null}={}) {
    this.root=root;this.relief=relief;this.onOpen=onOpen;this.onClose=onClose
    this.isOpen=false;this.worldView=globalView(ARRIVAL_GEO.lon,ARRIVAL_GEO.lat,localSpan(8000))
    this.localRaster=null;this.localBounds=null;this.facilities=[]
    this.getChannel=getChannel;this.stream=stream;this.loadGeneration=0
    this.worldRaster=null;this.worldChannel=null;this.worldError=null
    const doc=root.ownerDocument
    this.dialog=doc.createElement("dialog")
    this.dialog.setAttribute("aria-label","Earth surface atlas")
    this.dialog.style.cssText="margin:auto;padding:14px;box-sizing:border-box;width:min(96vw,1320px);max-height:94vh;overflow:auto;background:#081421;color:#d1fae5;border:1px solid #638e81;border-radius:10px;font:12px monospace"
    const title=doc.createElement("h2")
    title.textContent="EARTH · SURFACE ATLAS"
    title.style.cssText="font:bold 18px monospace;margin:0 0 8px;color:#a7f3d0"
    const bar=doc.createElement("div")
    bar.style.cssText="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px"
    const button=(label,fn)=>{
      const b=doc.createElement("button")
      b.type="button";b.textContent=label
      b.style.cssText="border:1px solid #638e81;border-radius:4px;padding:6px 9px;background:#142b32;color:#d1fae5;cursor:pointer"
      b.addEventListener("click",fn);bar.append(b);return b
    }
    this.closeButton=button("Close [Esc]",()=>this.close())
    button("Center on me",()=>{if(this.pose)this.centerLocal(this.pose.x,this.pose.z,4000)})
    button("Shuttle",()=>this.centerLocal(0,0,4000))
    button("Settlement",()=>this.centerLocal(0,0,300))
    button("Full region",()=>this.centerLocal(0,0,ATLAS_MAX_SPAN*2))
    button("Whole Earth",()=>{this.worldView=globalView(this.worldView.lon,0,360);this.draw();void this.loadWorld()})
    button("Retry terrain",()=>void this.loadWorld())
    button("+",()=>this.zoom(.7))
    button("−",()=>this.zoom(1/.7))
    this.canvas=doc.createElement("canvas")
    this.canvas.width=SIZE*2;this.canvas.height=HEIGHT*2
    this.canvas.style.cssText="display:block;width:100%;height:auto;aspect-ratio:2/1;margin:auto;background:#101827;cursor:grab;touch-action:none;border:1px solid #638e81"
    this.canvas.setAttribute("role","img")
    this.canvas.setAttribute("aria-label","Interactive north-up terrain atlas")
    this.ctx=this.canvas.getContext("2d")
    this.status=doc.createElement("p")
    this.status.style.cssText="margin:8px 0 4px;color:#f5d77a"
    const hint=doc.createElement("p")
    hint.textContent="Drag anywhere on Earth · Scroll to zoom · Settlement for facility detail · Gold = shuttle · Cyan = public facility · Amber = restricted · White = you. Coarse global relief is not walking coverage."
    hint.style.cssText="margin:4px 0;color:#9caeb8"
    this.dialog.append(title,bar,this.canvas,this.status,hint);root.append(this.dialog)
    this.dialog.addEventListener("cancel",e=>{e.preventDefault();this.close()})
    this.dialog.addEventListener("close",()=>{if(this.isOpen){this.isOpen=false;this.endDrag();this.cancelWorldLoad();this.onClose()}})
    this.canvas.addEventListener("wheel",e=>{
      if(!this.isOpen)return
      e.preventDefault()
      const rect=this.canvas.getBoundingClientRect()
      this.zoom(Math.exp(clamp(e.deltaY,-240,240)*.0025),
        clamp((e.clientX-rect.left)/rect.width,0,1),clamp((e.clientY-rect.top)/rect.height,0,1))
    },{passive:false})
    this.canvas.addEventListener("pointerdown",e=>{
      if(!this.isOpen||e.button!==0||this.drag)return
      e.preventDefault()
      this.drag={id:e.pointerId,x:e.clientX,y:e.clientY}
      this.canvas.style.cursor="grabbing"
      // The native WebKit window may reject pointer capture. Window-level
      // move/release handlers still complete the gesture in that case.
      try {this.canvas.setPointerCapture?.(e.pointerId)} catch {}
    })
    doc.defaultView.addEventListener("pointermove",e=>{
      if(!this.isOpen||!this.drag||this.drag.id!==e.pointerId)return
      if(e.pointerType==="mouse" && !(e.buttons&1)){this.endDrag();return}
      const size=this.canvas.getBoundingClientRect().width
      if(size>0)this.pan(e.clientX-this.drag.x,e.clientY-this.drag.y,size)
      this.drag.x=e.clientX;this.drag.y=e.clientY
      e.preventDefault()
    },true)
    for(const event of ["pointerup","pointercancel"])
      doc.defaultView.addEventListener(event,e=>{if(this.drag?.id===e.pointerId)this.endDrag()},true)
    this.canvas.addEventListener("lostpointercapture",e=>{if(this.drag?.id===e.pointerId)this.endDrag()})
    doc.defaultView.addEventListener("blur",()=>this.endDrag())
    // Capture before walking/flight shortcuts are registered. Keep keyboard
    // activation and native modal focus behavior; block gameplay keys.
    doc.defaultView.addEventListener("keydown",e=>{
      if(!this.isOpen)return
      if(e.code==="Escape"){e.preventDefault();e.stopImmediatePropagation();this.close();return}
      if(e.code==="Tab"||e.code==="Enter"||e.code==="Space"&&e.target?.closest?.("button")){
        e.stopImmediatePropagation();return
      }
      if(["ArrowLeft","ArrowRight","ArrowUp","ArrowDown"].includes(e.code)){
        const dx=e.code==="ArrowLeft"?60:e.code==="ArrowRight"?-60:0
        const dy=e.code==="ArrowUp"?60:e.code==="ArrowDown"?-60:0
        this.pan(dx,dy,SIZE)
      }
      e.preventDefault();e.stopImmediatePropagation()
    },true)
    doc.defaultView.addEventListener("keyup",e=>{if(this.isOpen)e.stopImmediatePropagation()},true)
  }
  open(pose) {
    if(this.isOpen||!this.ctx)return
    this.pose=pose
    if(!this.localRaster){
      const canvas=this.root.ownerDocument.createElement("canvas")
      canvas.width=canvas.height=this.relief.width
      this.localBounds=geographicLocalRelief(this.relief.getContext("2d"),canvas.getContext("2d"),HALF,canvas.width)
      this.localRaster=canvas
    }
    this.dialog.showModal()
    this.isOpen=true;this.onOpen();this.closeButton.focus()
    this.centerLocal(pose.x,pose.z,8000);void this.loadWorld()
  }
  endDrag() {
    const drag=this.drag
    this.drag=null;this.canvas.style.cursor="grab"
    if(drag){try {if(this.canvas.hasPointerCapture?.(drag.id))this.canvas.releasePointerCapture(drag.id)} catch {}}
  }
  close(focus=true) {
    if(!this.isOpen)return
    this.isOpen=false;this.endDrag();this.cancelWorldLoad()
    this.dialog.close()
    if(focus)this.onClose()
  }
  centerLocal(x,z,metres){
    const geo=localToGeo(x,z)
    this.worldView=globalView(geo.lon,geo.lat,localSpan(metres));this.draw()
  }
  setFacilities(boxes){this.facilities=atlasFacilities(boxes)}
  pan(dx,dy,size){
    this.worldView=globalPan(this.worldView,dx,dy,size);this.draw()
  }
  zoom(factor,fx=.5,fy=.5){
    this.worldView=globalZoom(this.worldView,factor,fx,fy,HEIGHT/SIZE);this.draw()
  }
  cancelWorldLoad(){
    if(this.worldLoading){this.loadGeneration++;this.stream?.cancel();this.worldLoading=false}
  }
  async loadWorld(){
    this.worldError=null
    const channel=this.getChannel()
    if(channel!==this.worldChannel){
      this.cancelWorldLoad();this.worldRaster=null;this.worldChannel=channel
    }
    this.draw()
    if(this.worldRaster||this.worldLoading)return
    if(!this.stream||channel?.state!=="joined"){
      this.worldError="Global terrain unavailable — reconnect or configure the server terrain packs.";this.draw();return
    }
    const generation=++this.loadGeneration
    this.worldLoading=true;this.draw()
    const tiles=[]
    try{
      await this.stream.load(channel,globalKeys(),tile=>tiles.push(tile))
      if(generation!==this.loadGeneration||!this.isOpen)return
      const canvas=this.root.ownerDocument.createElement("canvas")
      canvas.width=720;canvas.height=360
      const ctx=canvas.getContext("2d")
      if(!ctx)throw Error("map canvas unavailable")
      buildGlobalRelief(ctx,tiles)
      this.worldRaster=canvas
    }catch(error){
      if(generation===this.loadGeneration)this.worldError="Global map unavailable: "+String(error.message||error)+" · Retry terrain"
    }finally{
      if(generation===this.loadGeneration){this.worldLoading=false;this.draw()}
    }
  }
  update(pose,time){
    this.pose=pose
    if(time-(this.lastDraw??-Infinity)>=100){this.lastDraw=time;this.draw()}
  }
  draw() {
    if(!this.isOpen||!this.pose)return
    const c=this.ctx,w=SIZE,h=HEIGHT,v=this.worldView
    const project=(x,z)=>{
      const geo=localToGeo(x,z)
      return globalPoint(v,geo.lon,geo.lat,w,h)
    }
    const visible=p=>p.x>=0&&p.x<=w&&p.y>=0&&p.y<=h
    const label=(p,text,color,offset=-12)=>{
      if(!visible(p))return
      c.font="bold 13px monospace";c.textAlign=p.x>w*.7?"right":"left"
      const x=p.x+(p.x>w*.7?-9:9),y=clamp(p.y+offset,17,h-8)
      c.strokeStyle="#081421";c.lineWidth=4;c.strokeText(text,x,y);c.fillStyle=color;c.fillText(text,x,y)
    }
    const raster=(canvas,bounds)=>{
      if(!canvas||!bounds)return
      for(const r of geographicRasterRects(v,bounds,w,h,canvas.width,canvas.height))
        c.drawImage(canvas,r.sx,r.sy,r.sw,r.sh,r.x,r.y,r.w,r.h)
    }
    c.setTransform(2,0,0,2,0,0);c.clearRect(0,0,w,h)
    c.fillStyle="#101827";c.fillRect(0,0,w,h)
    c.imageSmoothingEnabled=true
    raster(this.worldRaster,WORLD_BOUNDS)
    raster(this.localRaster,this.localBounds)
    // Explicit line distinguishes fine local walking terrain from overview.
    const footprint=(points,color,fill=null)=>{
      if(points.some(p=>!Number.isFinite(p.x)||!Number.isFinite(p.y)))return
      if(points.some((p,i)=>Math.abs(p.x-points[(i+1)%points.length].x)>w*2))return
      c.beginPath();points.forEach((p,i)=>i?c.lineTo(p.x,p.y):c.moveTo(p.x,p.y));c.closePath()
      if(fill){c.fillStyle=fill;c.fill()}
      c.strokeStyle=color;c.lineWidth=1.4;c.stroke()
    }
    const rectangle=(x0,z0,x1,z1)=>[project(x0,z0),project(x1,z0),project(x1,z1),project(x0,z1)]
    c.save();c.beginPath();c.rect(0,0,w,h);c.clip()
    if(v.span<=5){
      c.setLineDash([5,4]);footprint(rectangle(-HALF,-HALF,HALF,HALF),"#aed5c2");c.setLineDash([])
    }
    const home=project(0,0),self=project(this.pose.x,this.pose.z)
    if(this.facilities.length){
      if(v.span<=localSpan(1200)){
        footprint(rectangle(-42,-42,42,42),"#b8c7cb","rgba(152,165,171,.45)")
        for(const f of this.facilities){
          const p=project(f.x,f.z)
          const color=f.restricted?"#e7b65e":"#77d8c6"
          footprint(rectangle(f.x-f.width/2,f.z-f.depth/2,f.x+f.width/2,f.z+f.depth/2),
            color,f.restricted?"rgba(170,133,65,.6)":"rgba(58,132,126,.65)")
          label(p,f.label,color)
        }
      }else if(visible(home)){
        c.fillStyle="#77d8c6";c.beginPath();c.arc(home.x,home.y,6,0,Math.PI*2);c.fill()
        label(home,"CONTINENTAL GATEWAY","#77d8c6",-16)
      }
    }
    if(visible(home)&&v.span<=localSpan(1200)){
      c.fillStyle="#f5d77a";c.fillRect(home.x-3,home.y-3,6,6)
      label(home,"RETURN SHUTTLE","#f5d77a",18)
    }else if(!this.facilities.length&&visible(home)){
      c.fillStyle="#f5d77a";c.fillRect(home.x-4,home.y-4,8,8)
      label(home,"EARTH ARRIVAL","#f5d77a")
    }
    if(visible(self)){
      c.save();c.translate(self.x,self.y);c.rotate(this.pose.yaw)
      c.fillStyle="#fff";c.strokeStyle="#081421";c.lineWidth=1.5
      c.beginPath();c.moveTo(0,-9);c.lineTo(6,7);c.lineTo(0,4);c.lineTo(-6,7);c.closePath();c.fill();c.stroke();c.restore()
      label(self,"YOU","#fff",31)
    }
    c.restore()
    c.strokeStyle="#638e81";c.strokeRect(.5,.5,w-1,h-1)
    c.fillStyle="#fff";c.font="bold 13px monospace";c.textAlign="center";c.fillText("N ↑",w/2,20)
    const centre=geoToLocal(v.lat,v.lon)
    const local=Math.abs(centre.x)<=HALF&&Math.abs(centre.z)<=HALF
    const km=v.span*111.195*Math.cos(v.lat*Math.PI/180)
    const distance=km>=1?km.toFixed(km>=100?0:1)+" km":Math.round(km*1000)+" m"
    const status="Center "+v.lat.toFixed(4)+"°, "+v.lon.toFixed(4)+"° · Horizontal scale at center "+distance+
      " · "+(local?"Local terrain at center":"Outside verified walking region")
    this.status.textContent=status+(this.worldError?" · "+this.worldError:this.worldLoading?" · Loading global relief…":"")
  }
}
