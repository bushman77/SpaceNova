// The server supplies availability, order and base costs. Only the artwork
// lives here. Keep one copy of every design even for short research lists.

// Categories in catalogue order. The server decides which designs are
// researched, so a category only appears once something in it is unlocked.
export function groupsOf(designs){
  const seen=[]
  for(const b of designs||[])if(!seen.includes(groupOf(b)))seen.push(groupOf(b))
  return seen
}

export function groupOf(design){return design?.group||"Construction"}

// One category at a time, padded to a fixed width so the strip does not
// resize as you move between categories holding different numbers of pieces.
export function groupRow(designs,id,slots=10){
  const current=(designs||[]).find(b=>b.id===id)
  if(!current)return []
  const pieces=designs.filter(b=>groupOf(b)===groupOf(current))
  const at=pieces.findIndex(b=>b.id===id)
  const start=Math.max(0,Math.min(at-Math.floor(slots/2),pieces.length-slots))
  const shown=pieces.slice(start,start+slots)
  const row=shown.map(piece=>({piece,active:piece.id===id}))
  while(row.length<slots)row.push({piece:null,active:false})
  return row
}

// Each path is drawn in a 48-unit square, with light on the upper left.
export function piecePaths(shape){
  const paths=[]
  const face=(tone,d)=>paths.push([tone,d])
  function slab(x,y,w,h,r=5){
    face("side",`M${x+w} ${y}l${r} -${r}v${h}l-${r} ${r}Z`)
    face("top",`M${x} ${y}l${r} -${r}h${w}l-${r} ${r}Z`)
    face("front",`M${x} ${y}h${w}v${h}h-${w}Z`)
  }
  switch(shape){
    case "wall": case "half_wall":{
      const y=shape==="wall"?11:23
      slab(5,y,32,40-y)
      for(let j=y+6;j<40;j+=6)face("line",`M5 ${j}h32m-16 0v-6`)
      break
    }
    case "window": case "slit_wall": case "doorway": case "wide_passage":{
      const w={window:6,slit_wall:13,doorway:8,wide_passage:4}[shape]
      slab(5,14,w,27,4);slab(38-w,14,w,27,4)
      if(shape==="window"||shape==="slit_wall")slab(5,31,33,10,4)
      slab(5,10,33,6,4)
      break
    }
    case "railing":
      for(const x of [5,20,35])slab(x,21,4,19,3)
      for(const y of [18,29])slab(4,y,36,4,3)
      break
    case "pillar": case "column":
      slab(12,38,20,4,4)
      if(shape==="pillar")slab(15,12,14,25,4)
      else{
        face("front","M17 11H31L33 36Q25 40 15 36Z")
        face("side","M28 11H31L33 36L29 37Z")
        face("line","M20 13L19 36M24 13V36")
      }
      slab(12,9,20,4,4)
      break
    case "triangle_floor":
      face("side","M4 18L43 23L23 36V40L43 27V23Z")
      face("front","M4 18L23 36V40L4 22Z")
      face("top","M4 18L43 23L23 36Z")
      break
    case "round_floor":
      face("front","M4 23Q23 48 44 23V27Q23 52 4 27Z")
      face("top","M4 23L24 11L44 23Q23 48 4 23Z")
      break
    case "flat_roof": case "floor": case "foundation":{
      const y=shape==="foundation"?7:14,h=shape==="foundation"?17:4
      face("front",`M4 ${y+10}l20 10v${h}l-20 -10Z`)
      face("side",`M24 ${y+20}l20 -10v${h}l-20 10Z`)
      face("top",`M4 ${y+10}l20 -10l20 10l-20 10Z`)
      if(shape==="floor")face("line","M14 19L34 29M14 29L34 19")
      if(shape==="flat_roof")face("line","M7 25V20L24 11L41 20V25M24 11V15")
      break
    }
    case "pitched_roof":
      face("top","M3 34L17 15L29 8L15 27Z")
      face("side","M17 15L29 8L45 27L33 34Z")
      face("front","M3 34L17 15L33 34V38H3Z")
      break
    case "pyramid_roof":
      face("top","M3 29L24 6L24 40Z")
      face("side","M24 6L45 29L24 40Z")
      face("line","M3 29L24 40L45 29")
      break
    case "corner_roof":
      face("front","M4 27L23 39L11 9Z")
      face("top","M11 9L44 25L23 39Z")
      face("side","M4 27L23 39L44 25V29L23 43L4 31Z")
      break
    case "sloped_roof": case "ramp":
      face("side","M5 30L19 9V22L5 34Z")
      face("top","M5 30L19 9L43 15L29 36Z")
      face("front","M5 30L29 36V40L5 34Z")
      face("side",shape==="ramp"?"M29 36L43 15V29L29 40Z":"M29 36L43 15V19L29 40Z")
      if(shape==="sloped_roof")face("line","M13 32L27 11M21 34L35 13")
      break
    case "deck":
      for(const x of [5,19,33])slab(x,26,5,11,3)
      slab(4,20,35,6,5)
      break
    case "flight":
      for(let i=0;i<6;i++)slab(4+i*4,39-i*6,16,3,3)
      face("line","M5 31L26 3M5 31V39M26 3V11")
      break
    case "stairs":
      for(let i=4;i>=0;i--)slab(4+i*4,36-i*6,20,5+i*3,4)
      break
    case "crate":
      slab(8,19,28,19,4)
      slab(5,14,34,7,4)
      face("line","M22 21V38")
      break
    default:slab(9,17,24,20)
  }
  return paths
}

function icon(shape,document){
  const ns="http://www.w3.org/2000/svg",svg=document.createElementNS(ns,"svg")
  svg.setAttribute("viewBox","0 0 48 48");svg.setAttribute("aria-hidden","true")
  for(const [tone,d] of piecePaths(shape)){
    const path=document.createElementNS(ns,"path")
    path.setAttribute("d",d);path.setAttribute("class",tone);svg.append(path)
  }
  return svg
}

export class ConstructionStrip {
  constructor(root,choose,chooseGroup){
    this.root=root
    this.row=root.querySelector(".build-pieces")
    this.label=root.querySelector(".build-name")
    this.group=root.querySelector(".build-group")
    this.counter=root.querySelector(".build-count")
    this.tabs=root.querySelector(".build-tabs")
    this.materials=root.querySelector(".build-materials")
    root.addEventListener("click",event=>{
      const tab=event.target.closest("button[data-group]")
      if(tab){chooseGroup?.(tab.dataset.group);return}
      const stepper=event.target.closest("button[data-step]")
      if(stepper){choose(Number(stepper.dataset.step));return}
      const piece=event.target.closest("button[data-piece]")
      if(piece)choose(piece.dataset.piece)
    })
  }
  hide(){this.root.hidden=true}
  show(designs,id,held){
    const current=(designs||[]).find(b=>b.id===id)
    if(!current){this.hide();return}
    // Polls deliver a fresh array even when all unlocks are unchanged.
    const key=JSON.stringify([id,held,designs])
    this.root.hidden=false
    if(this.key===key)return
    this.key=key
    const doc=this.root.ownerDocument
    const group=groupOf(current)
    const pieces=designs.filter(b=>groupOf(b)===group)
    this.label.textContent=current.name
    this.group.textContent=group
    this.counter.textContent=
      String(pieces.findIndex(b=>b.id===id)+1).padStart(2,"0")+" / "+String(pieces.length).padStart(2,"0")

    this.tabs?.replaceChildren(...groupsOf(designs).map(name=>{
      const tab=doc.createElement("button")
      tab.type="button";tab.dataset.group=name;tab.textContent=name
      tab.setAttribute("aria-pressed",String(name===group))
      return tab
    }))

    // Affordability is advisory artwork. The server decides every build.
    this.materials?.replaceChildren(...materialsOf(current).map(({name,quantity})=>{
      const line=doc.createElement("li")
      const short=Number.isInteger(held)&&held<quantity
      line.className=short?"build-material short":"build-material"
      const label=doc.createElement("span");label.textContent=name
      const count=doc.createElement("b")
      count.textContent=Number.isInteger(held)?quantity+" ("+held+")":String(quantity)
      line.append(label,count)
      return line
    }))

    this.row.replaceChildren(...groupRow(designs,id).map(({piece,active})=>{
      const button=doc.createElement("button")
      button.type="button"
      if(!piece){button.className="empty";button.disabled=true;button.tabIndex=-1
        button.setAttribute("aria-hidden","true");return button}
      button.dataset.piece=piece.id
      button.setAttribute("aria-pressed",String(active))
      button.title=piece.name+(piece.granite?" \u00b7 "+piece.granite+" granite":"")
      button.setAttribute("aria-label",button.title)
      if(Number.isInteger(held)&&piece.granite>held)button.classList.add("short")
      button.append(icon(piece.shape,doc))
      return button
    }))
  }
}

// Only granite is spent today. The shape is a list so that a second material
// needs artwork and a server cost, not another layout.
export function materialsOf(design){
  return design?.granite?[{name:"Granite",quantity:design.granite}]:[]
}
