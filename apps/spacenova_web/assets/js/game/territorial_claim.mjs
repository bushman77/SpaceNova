import {CLAIM_HEIGHT} from "./storeys.mjs"
import * as THREE from "three"

export const GRID_RADIUS=5, CONSOLE_RELIEF=1.25
export const gridRadius=row=>row?.grid_radius??GRID_RADIUS
export const claimHalf=row=>2*gridRadius(row)+1
export const CLAIM_HALF=claimHalf(),CLAIM_SIZE=2*CLAIM_HALF
export const TERRITORY_HALF=8000
export const PROTECTED={min_x:-75,max_x:75,min_z:-75,max_z:75}
export function claimBounds(x,z,row){
  const half=claimHalf(row)
  return {min_x:x-half,max_x:x+half,min_z:z-half,max_z:z+half}
}
export const overlaps=(a,b)=>a.min_x<=b.max_x&&a.max_x>=b.min_x&&a.min_z<=b.max_z&&a.max_z>=b.min_z
export const contains=(a,b)=>a.min_x<=b.min_x&&a.max_x>=b.max_x&&a.min_z<=b.min_z&&a.max_z>=b.max_z
export function validPlot(b,row){
  const size=2*claimHalf(row)
  if(![2,GRID_RADIUS].includes(gridRadius(row)))return false
  return b&&[b.min_x,b.max_x,b.min_z,b.max_z].every(Number.isFinite)&&
    b.min_x>=-TERRITORY_HALF&&b.max_x<=TERRITORY_HALF&&b.min_z>=-TERRITORY_HALF&&b.max_z<=TERRITORY_HALF&&
    Math.abs(b.max_x-b.min_x-size)<1e-6&&Math.abs(b.max_z-b.min_z-size)<1e-6
}
// Local axes are east (+x) and south (+z). Touching a protected edge
// still counts as overlap, so round the shortest exit up past that edge.
function exitHint(plot,zone){
  const moves=[[zone.max_x-plot.min_x,"east"],[plot.max_x-zone.min_x,"west"],
    [zone.max_z-plot.min_z,"south"],[plot.max_z-zone.min_z,"north"]]
  const [metres,direction]=moves.sort((a,b)=>a[0]-b[0])[0]
  return "move "+(Math.floor(metres)+1)+" m "+direction
}
export function claimBlocker(b,world){
  if(!b)return "Invalid claim area"
  if(world.territories?.some(t=>t.owned))return "You already have a claim in this region"
  if(!validPlot(b)){
    const moves=[[b.max_x-TERRITORY_HALF,"west"],[-TERRITORY_HALF-b.min_x,"east"],
      [b.max_z-TERRITORY_HALF,"north"],[-TERRITORY_HALF-b.min_z,"south"]]
    return "Zone edge · move "+moves.filter(([n])=>n>0).map(([n,d])=>Math.ceil(n)+" m "+d).join(" and ")
  }
  const zone=overlaps(PROTECTED,b)?PROTECTED:world.settlementBounds?.find(a=>overlaps(a,b))
  if(zone)return "Protected settlement · "+exitHint(b,zone)
  const other=world.territories?.find(t=>overlaps(t.territory,b))
  if(other)return "Another claim · "+exitHint(b,other.territory)
  const obstacle=world.placementBounds?.find(a=>overlaps(a,b))
  if(obstacle)return "Plot overlaps equipment · "+exitHint(b,obstacle)
  for(const i of [0,CLAIM_HALF,CLAIM_SIZE])for(const j of [0,CLAIM_HALF,CLAIM_SIZE]){
    if(!Number.isFinite(world.ground(b.min_x+i,b.min_z+j)))return "Part of the plot has no supported ground · shift the claim"
  }
  return ""
}
export function claimable(b,world){
  return !claimBlocker(b,world)
}
export function withinOwnedClaim(b,world){
  return !!world.territories?.some(t=>t.owned&&contains(t.territory,b))
}

// The skirt embeds into the hillside below the level console. It occupies
// the same horizontal collider and is omitted once a foundation is built.
export function consoleFooting(){
  const skirt=new THREE.Mesh(new THREE.BoxGeometry(.74,CONSOLE_RELIEF,.74),
    new THREE.MeshStandardMaterial({color:0x26363d,roughness:.9}))
  skirt.position.y=-CONSOLE_RELIEF/2
  return skirt
}

// Built-in temporary original pedestal art. The independent, fixed physical
// box is 0.8 x 1.2 x 0.8 m; no locally installed GLB is required.
export function claimConsole(){
  const model=new THREE.Group()
  const metal=new THREE.MeshStandardMaterial({color:0x475763,roughness:.8,metalness:.35})
  const dark=new THREE.MeshStandardMaterial({color:0x192a31,roughness:.7})
  const screen=new THREE.MeshStandardMaterial({color:0x3cbbb8,emissive:0x155b58,emissiveIntensity:.8})
  function part(w,h,d,x,y,z,m){
    const mesh=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),m)
    mesh.position.set(x,y,z);model.add(mesh)
  }
  part(.76,.12,.76,0,.06,0,dark)
  part(.32,.84,.32,0,.54,0,metal)
  part(.68,.16,.56,0,1.02,0,dark)
  part(.55,.025,.40,0,1.112,.01,screen)
  part(.12,.09,.025,0,.94,.29,screen)
  return model
}

// The hologram is not a collider. Vertical corners and top/bottom edges make
// the entire parcel visible, independent of console rotation.
export function claimHologram(row){
  const size=2*claimHalf(row)
  const geo=new THREE.BoxGeometry(size,CLAIM_HEIGHT,size)
  const outline=new THREE.LineSegments(new THREE.EdgesGeometry(geo),
    new THREE.LineBasicMaterial({color:0x41de99,transparent:true,opacity:.85,depthWrite:false}))
  geo.dispose()
  outline.position.y=CLAIM_HEIGHT/2
  return outline
}

// Projected footprint only, never a collider. Keep a bright perimeter and a
// low translucent skirt so players can see the entire plot on uneven ground.
export function createClaimAreaProjection(){
  const steps=CLAIM_SIZE, side=steps+1, positions=new Float32Array(side*side*3), indices=[]
  for(let i=0;i<steps;i++)for(let j=0;j<steps;j++){
    const a=i*side+j,b=a+side
    indices.push(a,b,a+1,a+1,b,b+1)
  }
  const border=[]
  for(let i=0;i<steps;i++)border.push(i*side,(i+1)*side)
  for(let j=0;j<steps;j++)border.push(steps*side+j,steps*side+j+1)
  for(let i=steps;i>0;i--)border.push(i*side+steps,(i-1)*side+steps)
  for(let j=steps;j>0;j--)border.push(j,j-1)
  const surface=new THREE.BufferGeometry()
  surface.setAttribute("position",new THREE.BufferAttribute(positions,3))
  surface.setIndex(indices)
  const rim=new THREE.BufferGeometry(),edges=new THREE.BufferGeometry()
  rim.setAttribute("position",new THREE.BufferAttribute(new Float32Array(border.length/2*18),3))
  edges.setAttribute("position",new THREE.BufferAttribute(new Float32Array(border.length/2*12),3))
  const fillMaterial=new THREE.MeshBasicMaterial({color:0x41de99,side:THREE.DoubleSide,transparent:true,opacity:.18,depthWrite:false})
  const rimMaterial=new THREE.MeshBasicMaterial({color:0x41de99,side:THREE.DoubleSide,transparent:true,opacity:.28,depthWrite:false})
  const edgeMaterial=new THREE.LineBasicMaterial({color:0x41de99,transparent:true,opacity:.95,depthWrite:false})
  const root=new THREE.Group()
  const fill=new THREE.Mesh(surface,fillMaterial),skirt=new THREE.Mesh(rim,rimMaterial),outline=new THREE.LineSegments(edges,edgeMaterial)
  // Geometry updates with the terrain; disable stale frustum bounds.
  for(const o of [fill,skirt,outline])o.frustumCulled=false
  fill.renderOrder=1;skirt.renderOrder=2;outline.renderOrder=3
  root.add(fill,skirt,outline)
  return {root,steps,side,border,surface,rim,edges,materials:[fillMaterial,rimMaterial,edgeMaterial],key:null,supported:false}
}
export function updateClaimAreaProjection(area,world,x,y,z){
  const key=[x,y,z].join(":")
  if(area.key===key&&area.world===world)return area.supported
  area.key=key;area.world=world
  const {steps,side,border,surface,rim,edges}=area
  const pos=surface.attributes.position
  let supported=true
  for(let i=0;i<=steps;i++)for(let j=0;j<=steps;j++){
    const dx=-CLAIM_HALF+2*CLAIM_HALF*i/steps,dz=-CLAIM_HALF+2*CLAIM_HALF*j/steps
    const ground=world.ground(x+dx,z+dz)
    if(!Number.isFinite(ground))supported=false
    pos.setXYZ(i*side+j,dx,(Number.isFinite(ground)?ground-y:0)+.08,dz)
  }
  const rp=rim.attributes.position,ep=edges.attributes.position
  let r=0,e=0
  const point=(index,raise=0)=>[pos.getX(index),pos.getY(index)+raise,pos.getZ(index)]
  for(let k=0;k<border.length;k+=2){
    const a=point(border[k]),b=point(border[k+1]),c=point(border[k],.55),d=point(border[k+1],.55)
    for(const v of [a,b,c,c,b,d])rp.setXYZ(r++,...v)
    for(const v of [a,b,c,d])ep.setXYZ(e++,...v)
  }
  for(const attribute of [pos,rp,ep])attribute.needsUpdate=true
  area.supported=supported
  return supported
}
export function colorClaimArea(area,valid){
  for(const material of area.materials)material.color.setHex(valid?0x41de99:0xef5350)
}
