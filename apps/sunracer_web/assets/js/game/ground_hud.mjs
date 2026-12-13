// Presentation-only ground HUD. Existing panel controllers retain ownership.
import {compiledSurfaceId} from "./compiled_surface_state.mjs"

export function groundHudMode(docked,pose,displayMode){
  return Boolean(docked&&compiledSurfaceId(pose)&&displayMode!=="sbs")
}

export class GroundHud {
  constructor(root){
    this.root=root
    this.doc=root.ownerDocument
    this.active=false
    this.options={map:false,missions:false,diagnostics:false,full:false}
    this.bar=this.doc.createElement("section")
    this.bar.className="ground-hud-bar"
    this.bar.hidden=true
    this.bar.setAttribute("aria-label","Surface controls")
    const location=this.doc.createElement("div")
    location.className="ground-hud-location"
    const kicker=this.doc.createElement("small");kicker.textContent="SOL / EARTH"
    const name=this.doc.createElement("strong");name.textContent="Continental Gateway"
    this.status=this.doc.createElement("small")
    this.status.setAttribute("role","status")
    this.status.hidden=true
    location.append(kicker,name,this.status)
    this.bar.append(location)
    const controls=this.doc.createElement("div")
    controls.className="ground-hud-actions"
    this.buttons=new Map()
    for(const [key,label] of [["map","Map"],["missions","Missions"],["inventory","Inventory [I]"],["diagnostics","Diagnostics"],["full","Full HUD"]]){
      const button=this.doc.createElement("button")
      button.type="button";button.textContent=label
      if(key==="inventory"){
        button.addEventListener("click",()=>this.root.querySelector("#cockpit-inventory-open")?.click())
      }else{
        button.setAttribute("aria-pressed","false")
        button.addEventListener("click",()=>{
          this.options[key]=!this.options[key]
          this.apply()
        })
      }
      this.buttons.set(key,button);controls.append(button)
    }
    this.bar.append(controls)
    this.help=this.doc.createElement("div")
    this.help.className="ground-hud-help"
    this.help.textContent="WASD move · Click to look · Esc release mouse · E interact"
    this.help.hidden=true
    root.append(this.bar,this.help)
  }
  setStatus(message){
    const value=message||""
    if(this.status.textContent!==value)this.status.textContent=value
    this.status.hidden=!value
  }
  sync(docked,pose,displayMode){
    const active=groundHudMode(docked,pose,displayMode)
    if(active===this.active)return
    this.active=active
    if(!active){this.options={map:false,missions:false,diagnostics:false,full:false};this.setStatus("")}
    this.apply()
  }
  apply(){
    const {root,active,options}=this
    if(active){
      root.dataset.groundHud="true"
      for(const [key,value] of Object.entries(options)){
        root.dataset["ground"+key[0].toUpperCase()+key.slice(1)]=String(value)
      }
    }else{
      for(const key of ["groundHud","groundMap","groundMissions","groundDiagnostics","groundFull"])delete root.dataset[key]
    }
    this.bar.hidden=!active;this.help.hidden=!active
    for(const [key,value] of Object.entries(options)){
      this.buttons.get(key).setAttribute("aria-pressed",String(value))
    }
    this.buttons.get("full").textContent=options.full?"Minimal HUD":"Full HUD"
  }
}
