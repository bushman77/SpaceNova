// The server supplies availability, order and base costs. Only the artwork
// lives here. Keep one copy of every design even for short research lists.
export function pieceWindow(designs,id){
  const index=designs.findIndex(b=>b.id===id)
  if(index<0)return []
  const count=Math.min(9,designs.length),start=-Math.floor(count/2)
  return Array.from({length:count},(_,i)=>{
    const offset=start+i
    return {offset,piece:designs[(index+offset+designs.length)%designs.length]}
  })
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
  constructor(root,choose){
    this.root=root
    this.row=root.querySelector(".build-pieces")
    this.label=root.querySelector(".build-name")
    this.group=root.querySelector(".build-group")
    this.cost=root.querySelector(".build-cost")
    this.counter=root.querySelector(".build-count")
    root.addEventListener("click",event=>{
      const button=event.target.closest("button[data-step]")
      if(button)choose(Number(button.dataset.step))
    })
  }
  hide(){this.root.hidden=true}
  show(designs,id){
    const index=designs.findIndex(b=>b.id===id)
    if(index<0){this.hide();return}
    // Polls deliver a fresh array even when all unlocks are unchanged.
    const key=JSON.stringify([id,designs])
    this.root.hidden=false
    if(this.key===key)return
    this.key=key
    const current=designs[index]
    this.label.textContent=current.name
    this.group.textContent=current.group||"Construction"
    this.counter.textContent=String(index+1).padStart(2,"0")+" / "+designs.length
    this.cost.textContent=current.granite?current.granite+" granite"+(current.shape==="foundation"?" / block":""):""
    this.row.replaceChildren(...pieceWindow(designs,id).map(({piece,offset})=>{
      const button=this.root.ownerDocument.createElement("button")
      button.type="button";button.dataset.step=offset
      button.setAttribute("aria-pressed",String(offset===0))
      button.title=piece.name+(piece.granite?" · "+piece.granite+" granite":"")
      button.setAttribute("aria-label",button.title)
      button.append(icon(piece.shape,this.root.ownerDocument))
      return button
    }))
  }
}
