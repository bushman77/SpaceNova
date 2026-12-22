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
    this.walkingLayout="left_turn"
    // Reset the earlier reversed default once; retain explicit v2 choices.
    try{if(this.doc.defaultView?.localStorage.getItem("spacenova:walking-stick-layout:v2")==="right_turn")this.walkingLayout="right_turn"}catch{}
    this.onLayoutChange=()=>{}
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
    this.assignment=this.doc.createElement("span")
    this.assignment.className="ground-hud-assignment"
    this.assignment.setAttribute("aria-live","polite")
    this.assignment.hidden=true
    location.append(kicker,name,this.assignment,this.status)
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
    const controller=this.doc.createElement("button")
    controller.type="button";controller.textContent="Controller";controller.setAttribute("aria-expanded","false")
    controls.append(controller)
    this.controllerButton=controller
    this.bar.append(controls)
    this.controllerPanel=this.doc.createElement("section")
    this.controllerPanel.className="ground-controller-panel"
    this.controllerPanel.hidden=true
    const title=this.doc.createElement("strong");title.textContent="On-foot controller"
    const help=this.doc.createElement("p");help.textContent="Preferred: left stick walks and turns; right stick strafes and looks up/down. Select the other layout only if you want right-stick turning."
    this.layoutButton=this.doc.createElement("button");this.layoutButton.type="button"
    this.layoutButton.addEventListener("click",()=>this.setWalkingLayout(this.walkingLayout==="left_turn"?"right_turn":"left_turn"))
    this.stickReadout=this.doc.createElement("p");this.stickReadout.textContent="Move either stick to test its input."
    this.controllerPanel.append(title,help,this.layoutButton,this.stickReadout)
    controller.addEventListener("click",()=>{
      this.controllerPanel.hidden=!this.controllerPanel.hidden
      controller.setAttribute("aria-expanded",String(!this.controllerPanel.hidden))
    })
    this.updateLayoutLabel()
    this.help=this.doc.createElement("div")
    this.help.className="ground-hud-help"
    this.help.textContent="WASD move · Click to look · Esc release mouse · E interact"
    this.help.hidden=true
    root.append(this.bar,this.help,this.controllerPanel)
  }
  updateLayoutLabel(){
    this.layoutButton.textContent=this.walkingLayout==="left_turn"?"Left turn / right strafe (preferred)":"Left strafe / right turn"
  }
  setWalkingLayout(layout){
    this.walkingLayout=layout==="right_turn"?"right_turn":"left_turn"
    try{this.doc.defaultView?.localStorage.setItem("spacenova:walking-stick-layout:v2",this.walkingLayout)}catch{}
    this.updateLayoutLabel()
    this.onLayoutChange()
  }
  showStickSample(sample){
    if(this.controllerPanel.hidden)return
    const axis=v=>Number.isFinite(v)?v.toFixed(2):"0.00"
    const text=sample?.connected?
      "Left X "+axis(sample.left_x)+" | Y "+axis(sample.left_y)+"\nRight X "+axis(sample.right_x)+" | Y "+axis(sample.right_y):
      "Controller not reporting input"
    if(this.stickReadout.textContent!==text)this.stickReadout.textContent=text
  }
  setAssignment(goal){
    this.assignment.textContent=typeof goal?.hint==="string"?goal.hint:""
    this.assignment.hidden=!this.assignment.textContent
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
    if(!active){this.options={map:false,missions:false,diagnostics:false,full:false};this.setStatus("");this.controllerPanel.hidden=true;this.controllerButton.setAttribute("aria-expanded","false")}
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
