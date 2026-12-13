import {TerrainTileStream} from "./terrain_tile_stream.mjs"
import {terrainFrame, sphericalTileGeometry, nearbyTerrainKeys} from "./planetary_terrain.mjs"

const FACES=["px","nx","py","ny","pz","nz"]
const SCALE=1/1000000
const ARRIVAL=[45,-110]

// Visual-only static preview in the native Earth arrival HUD. A separate
// short-lived renderer never changes the player's authoritative camera or pose.
export class EarthTerrainPreview {
  constructor(THREE, anchor, getChannel, stream=new TerrainTileStream()) {
    this.T=THREE
    this.getChannel=getChannel
    this.stream=stream
    this.generation=0
    this.meshes=[]
    this.button=document.createElement("button")
    this.button.type="button"
    this.button.textContent="Earth terrain preview"
    this.button.className="mt-2 rounded border border-emerald-700 px-3 py-2 text-xs text-emerald-200"
    this.button.hidden=true
    this.button.addEventListener("click",()=>this.open())
    anchor.after(this.button)
  }
  setAvailable(available) {
    this.button.hidden=!available
    if(!available)this.close()
  }
  open() {
    if(this.panel||this.button.hidden)return
    const T=this.T
    try{
      this.renderer=new T.WebGLRenderer({antialias:true})
      this.renderer.setPixelRatio(1)
      this.renderer.setSize(480,300)
      this.renderer.domElement.style.cssText="display:block;width:100%;height:auto;max-width:480px"
      this.scene=new T.Scene()
      this.scene.background=new T.Color(0x101d2d)
      this.camera=new T.PerspectiveCamera(45,480/300,.01,60)
      this.material=new T.MeshBasicMaterial({vertexColors:true})
      this.group=new T.Group()
      this.group.scale.setScalar(SCALE)
      this.scene.add(this.group)
      const panel=document.createElement("section")
      panel.style.cssText="padding:8px;background:#142333;border:1px solid #42716e;margin-top:8px;color:#d1fae5;max-width:500px"
      this.panel=panel
      const title=document.createElement("p")
      title.textContent="Earth · NOAA ETOPO 2022 · coarse visual preview"
      panel.append(title)
      for(const [label,action] of [["Globe",()=>this.load("globe")],
        ["Arrival region",()=>this.load("region")],["Close",()=>this.close()]]){
        const button=document.createElement("button")
        button.type="button";button.textContent=label
        button.className="mr-2 rounded border border-emerald-700 px-2 py-1 text-xs"
        button.addEventListener("click",action)
        panel.append(button)
      }
      this.status=document.createElement("p")
      this.status.style.cssText="font-size:12px;margin:6px 0"
      panel.append(this.status,this.renderer.domElement)
      this.button.after(panel)
      this.load("globe")
    }catch(error){
      this.close()
      this.button.textContent="Preview unavailable — retry"
    }
  }
  clearMeshes(){
    for(const mesh of this.meshes){
      this.group.remove(mesh)
      mesh.geometry.dispose()
    }
    this.meshes=[]
  }
  close(){
    this.generation++
    this.stream.cancel()
    this.clearMeshes()
    this.material?.dispose()
    this.renderer?.dispose()
    this.renderer?.forceContextLoss()
    this.panel?.remove()
    this.panel=null;this.renderer=null;this.material=null;this.group=null
    this.scene=null;this.camera=null;this.status=null
  }
  async load(mode){
    if(!this.panel)return
    const generation=++this.generation
    this.stream.cancel()
    this.clearMeshes()
    this.status.textContent="Loading verified elevation tiles..."
    const T=this.T
    try{
      const globe=mode==="globe"
      const frame=terrainFrame(...ARRIVAL)
      const keys=globe?FACES.map(face=>[face,0,0,0]):
        nearbyTerrainKeys(...ARRIVAL,250000,5,64)
      const target=new T.Vector3(0,globe?-6.371:0,0)
      if(globe)this.camera.position.set(8,9,11)
      else this.camera.position.set(.55,.65,.85)
      this.camera.lookAt(target)
      const result=await this.stream.load(this.getChannel(),keys,tile=>{
        if(generation!==this.generation||!this.panel)return
        const geometry=sphericalTileGeometry(T,tile,frame)
        // Elevation bands only; blue negative elevations are NOT a water mask.
        const colors=new Float32Array(tile.heights.length*3)
        for(let i=0;i<tile.heights.length;i++){
          const h=tile.heights[i]
          const c=h<0?[.11,.32,.56]:h>3000?[.78,.76,.70]:h>1000?[.48,.41,.27]:[.26,.51,.31]
          colors.set(c,i*3)
        }
        geometry.setAttribute("color",new T.BufferAttribute(colors,3))
        const mesh=new T.Mesh(geometry,this.material)
        this.group.add(mesh);this.meshes.push(mesh)
        this.renderer.render(this.scene,this.camera)
      })
      if(generation===this.generation&&this.panel)
        this.status.textContent=result.count+" tiles · elevation colors only · not walkable terrain"
    }catch(error){
      if(generation===this.generation&&this.panel){
        this.clearMeshes()
        this.renderer.render(this.scene,this.camera)
        this.status.textContent="Terrain preview unavailable: "+String(error.message||error)
      }
    }
  }
}
