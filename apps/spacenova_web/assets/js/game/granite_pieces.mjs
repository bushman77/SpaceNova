import {PITCH,STOREYS} from "./storeys.mjs"
import * as THREE from "three"
import {graniteMaterial,mapGranite} from "./granite_material.mjs"
import {claimSurfaces,gridCell} from "./construction_grid.mjs"

const directions=[[0,-1],[-1,0],[0,1],[1,0]]
const supports=new Set(["wall","doorway","wide_passage","window","slit_wall","column","pillar"])
function roofSupported(i,j,pieces,has){
  const direct=(x,z)=>pieces.some(p=>p.i===x&&p.j===z&&supports.has(p.blueprint.shape))
  function side(dx,dz){
    for(let n=1;n<=4;n++){
      const x=i+dx*n,z=j+dz*n
      if(!has(x,z))return false
      if(direct(x,z))return true
    }
    return false
  }
  return direct(i,j)||(side(1,0)&&side(-1,0))||(side(0,1)&&side(0,-1))
}

export function piecePose(b,row,proposal,pilot,world){
  const cell=gridCell({...proposal,yaw:0},row)
  if(!row?.foundation||!cell)return null
  const {i,j}=cell, q=(Math.round(proposal.yaw/(Math.PI/2))+4)%4
  const [dx,dz]=directions[q], [w,h,d]=b.size_m
  const level=proposal.level??0
  if(!Number.isInteger(level)||level<0||level>=STOREYS||
    (level===STOREYS-1&&["flight","deck"].includes(b.shape)))return null
  const all=row.pieces||[],pieces=all.filter(p=>(p.level??0)===level)
  const below=all.filter(p=>(p.level??0)===level-1)
  const floor=level?below.filter(p=>p.blueprint.shape==="deck"):claimSurfaces(row)
  const has=(u,v)=>floor.some(t=>t.i===u&&t.j===v)
  const here=pieces.filter(p=>p.i===i&&p.j===j)
  const slot=b.socket, socket=slot==="edge"?"edge"+q:slot
  if(here.some(p=>p.socket===socket))return null
  const top=row.foundation.top_y+level*PITCH
  let rise=0
  if(slot==="flight"){
    const stacked=below.some(p=>p.i===i&&p.j===j&&p.socket==="flight"&&p.dx===dx&&p.dz===dz)
    const reverse="edge"+((q+2)%4),forward="edge"+q
    if((!level&&!i&&!j)||(!has(i,j)&&!stacked)||!has(i-dx,j-dz)||
       !pieces.some(p=>p.i===i+dx&&p.j===j+dz&&p.blueprint.shape==="deck")||
       here.some(p=>["roof","post",forward,reverse].includes(p.socket))||
       pieces.some(p=>p.i===i-dx&&p.j===j-dz&&[forward,"flight"].includes(p.socket))||
       all.some(p=>p.level===level+1&&p.i===i+dx&&p.j===j+dz&&p.socket===reverse))return null
  }else if(slot==="access"){
    if(level||has(i,j)||!has(i+dx,j+dz))return null
    const ground=world.terrainGround||world.ground
    const low=ground(cell.x-dx,cell.z-dz)
    rise=top-low
    if(!Number.isFinite(low)||rise<.05||rise>2)return null
    for(let a=-4;a<=4;a++)for(let c=-4;c<=4;c++){
      const y=ground(cell.x+a/4,cell.z+c/4)
      if(!Number.isFinite(y)||y>low+rise*(1+(a*dx+c*dz)/4)/2+.04)return null
    }
  }else if(!has(i,j))return null
  if(slot==="post"&&!level&&i===0&&j===0)return null
  if(["roof","post"].includes(slot)&&here.some(p=>p.socket==="flight"))return null
  if(slot==="edge"&&(pieces.some(p=>p.socket==="flight"&&(
    (p.i===i&&p.j===j&&(dx*p.dx+dz*p.dz)!==0)||
    (p.i===i+dx&&p.j===j+dz&&dx===p.dx&&dz===p.dz)))||
    below.some(p=>p.socket==="flight"&&p.i===i+dx&&p.j===j+dz&&dx===-p.dx&&dz===-p.dz)))return null
  if(slot==="roof"&&!roofSupported(i,j,pieces,has))return null
  if(slot==="edge"&&pieces.some(p=>p.i===i+dx&&p.j===j+dz&&p.socket==="edge"+((q+2)%4)))return null
  const offset=slot==="edge"?1-d/2:0
  const x=cell.x+dx*offset,z=cell.z+dz*offset,y=top+(slot==="roof"?2.4:-rise)
  const hx=(dx?d:w)/2,hz=(dx?w:d)/2
  if(Math.hypot(x-pilot.x,z-pilot.z)>4||
    (slot!=="roof"&&Math.abs(x-pilot.x)<=hx+.3&&Math.abs(z-pilot.z)<=hz+.3)||
    !world.clearBox(x-hx,x+hx,z-hz,z+hz,y+Math.min(.22,rise||h),y+(rise||h),true))return null
  return {x,y,z,yaw:proposal.yaw,level,cell,socket,scale:rise?rise/h:1}
}

// Retracting leaves sit inside the stone frame. The status strips
// and handles are readable from both sides, within the 20 cm wall.
function doorAssembly(model,width,height,open){
  const frame=new THREE.MeshStandardMaterial({color:0x263237,metalness:.45,roughness:.55})
  const skin=new THREE.MeshStandardMaterial({color:0x576967,metalness:.28,roughness:.68})
  const trim=new THREE.MeshStandardMaterial({color:0xc69554,metalness:.35,roughness:.52})
  const light=new THREE.MeshBasicMaterial({color:open?0x72ffdd:0xffaa46})
  function part(w,h,d,x,y,z,m){
    const mesh=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),m)
    mesh.position.set(x,y,z)
    model.add(mesh)
  }
  part(width,.072,.18,0,height-.036,0,frame)
  for(const side of [-1,1]){
    const edge=side*(width/2+.024)
    part(.048,height,.196,edge,height/2,0,frame)
    for(const face of [-1,1]){
      part(.044,.22,.012,edge,1.2,face*.093,light)
    }
    if(open)continue
    const x=side*width/4
    part(width/2,height-.072,.10,x,(height-.072)/2,0,frame)
    part(width/2-.068,height-.22,.118,x,(height-.072)/2,0,skin)
    part(.024,height-.18,.13,side*.055,(height-.072)/2,0,trim)
    part(width/2-.13,.034,.13,x,1.54,0,trim)
    part(.048,.28,.17,side*.13,1.04,0,frame)
    for(let k=0;k<3;k++)part(.26,.024,.13,x,.26+.055*k,0,frame)
  }
}

export function graniteModel(blueprint,preview=true,open=true,stone){
  const [w,h,d]=blueprint.size_m||[],s=blueprint.shape
  if(![w,h,d].every(v=>Number.isFinite(v)&&v>=.05&&v<=30))throw Error("Invalid construction blueprint")
  const model=new THREE.Group()
  const material=preview?new THREE.MeshBasicMaterial({color:0x41de99,transparent:true,opacity:.32,depthWrite:false}):
    stone||graniteMaterial()
  const lineMaterial=preview?new THREE.LineBasicMaterial({color:0x41de99,transparent:true,opacity:.8}):null
  function add(g,x=0,y=0,z=0){
    const mesh=new THREE.Mesh(preview?g:mapGranite(g,x,y,z),material)
    mesh.position.set(x,y,z)
    if(preview)mesh.add(new THREE.LineSegments(new THREE.EdgesGeometry(g),lineMaterial))
    model.add(mesh)
  }
  function block(a,b,c,x,y,z){add(new THREE.BoxGeometry(a,b,c),x,y,z)}
  // A variable-height closed stone prism. The diagonal divides corner roofs.
  function prism(heights){
    const g=new THREE.BufferGeometry(),v=[]
    for(const top of [false,true])for(const [i,[u,t]] of [[-1,-1],[1,-1],[1,1],[-1,1]].entries())
      v.push(u*w/2,top?heights[i]:0,t*d/2)
    g.setAttribute("position",new THREE.Float32BufferAttribute(v,3))
    g.setIndex([0,1,2,0,2,3,4,6,5,4,7,6,0,4,5,0,5,1,1,5,6,1,6,2,2,6,7,2,7,3,3,7,4,3,4,0])
    const faces=g.toNonIndexed();g.dispose();faces.computeVertexNormals();add(faces)
  }
  switch(s){
    case "foundation": case "floor": case "flat_roof":block(w,h,d,0,h/2,0);break
    case "wall": case "half_wall":{
      const n=preview?(s==="wall"?6:3):1
      for(let k=0;k<n;k++)block(w,h/n,d,0,(k+.5)*h/n,0)
      break
    }
    case "window": case "slit_wall": case "doorway": case "wide_passage":{
      const pier={window:.32,slit_wall:.82,doorway:.40,wide_passage:.16}[s]
      const sill=s==="window"||s==="slit_wall"?h*.38:0,lintel=h*.13
      const span=h-lintel-sill
      const stoneWidth=s==="doorway"&&!preview?pier-.048:pier
      for(const side of [-1,1])block(stoneWidth,span,d,side*(w-stoneWidth)/2,sill+span/2,0)
      if(sill)block(w,sill,d,0,sill/2,0)
      block(w,lintel,d,0,h-lintel/2,0)
      if(!preview&&s==="doorway")doorAssembly(model,w-2*pier,span,open)
      break
    }
    case "railing":
      for(const x of [-.91,0,.91])block(.12,h-.12,d,x,(h-.12)/2,0)
      for(const y of [.4,h-.06])block(w,.12,d,0,y,0)
      break
    case "column": case "pillar":
      for(const y of [.09,h-.09])block(w,.18,d,0,y,0)
      if(s==="pillar")block(.72*w,h-.36,.72*d,0,h/2,0)
      else add(new THREE.CylinderGeometry(w*.34,w*.4,h-.36,10),0,h/2,0)
      break
    case "triangle_floor": case "round_floor":{
      const path=new THREE.Shape()
      path.moveTo(0,0);path.lineTo(w,0)
      if(s==="round_floor")path.absarc(0,0,w,0,Math.PI/2,false)
      else path.lineTo(0,d)
      path.closePath()
      const g=new THREE.ExtrudeGeometry(path,{depth:h,bevelEnabled:false})
      add(g.rotateX(-Math.PI/2),-w/2,0,d/2);break
    }
    case "pyramid_roof":
      add(new THREE.ConeGeometry(w/Math.SQRT2,h,4).rotateY(Math.PI/4),0,h/2,0);break
    case "pitched_roof":{
      const path=new THREE.Shape()
      path.moveTo(-w/2,0);path.lineTo(0,h);path.lineTo(w/2,0);path.closePath()
      add(new THREE.ExtrudeGeometry(path,{depth:d,bevelEnabled:false}),0,0,-d/2);break
    }
    case "sloped_roof":prism([h,h,.12,.12]);break
    case "corner_roof":prism([h,.12,.12,.12]);break
    case "ramp":prism([h,h,0,0]);break
    case "deck":
      block(w,h*.6,d,0,h*.7,0)
      for(const x of [-.86,0,.86])block(.22,h*.4,d,x,h*.2,0)
      break
    case "flight":{
      // Open risers leave headroom below each successive flight.
      const steps=12,run=d/steps,rise=h/steps
      for(let n=0;n<steps;n++)block(w,rise,run,0,h-(n+.5)*rise,(n+.5)*run-d/2)
      for(const x of [-.88,.88]){
        const beam=new THREE.BoxGeometry(.12,.09,Math.hypot(d-2*run,h-2*rise))
        add(beam.rotateX(Math.atan2(h,d)),x,h/2-.12,0)
      }
      break
    }
    case "stairs":
      for(let k=0;k<8;k++)block(w,h*(8-k)/8,d/8,0,h*(8-k)/16,d*((k+.5)/8-.5))
      break
    case "crate":{
      // A banded stone chest: recessed body, overhanging lid, corner posts.
      const post=.14,lid=h*.18,body=h-lid
      block(w-post,body,d-post,0,body/2,0)
      block(w,lid,d,0,body+lid/2,0)
      for(const sx of [-1,1])for(const sz of [-1,1])
        block(post,body,post,sx*(w-post)/2,body/2,sz*(d-post)/2)
      break
    }
    default:throw Error("Invalid construction blueprint")
  }
  return {model,material,lineMaterial}
}
