import * as THREE from "three"
import {visualHash,mineralNoise} from "./surface_mining_art.mjs"

const kinds=new Set(["scrap_metal","polymer_scrap","copper_wire","salvaged_energy_cell"])
export const isSalvage=itemId=>kinds.has(itemId)
const clamp=n=>Math.max(0,Math.min(1,n))
const mix=(a,b,t)=>a+(b-a)*t

// Original tileable weathering: coarse oxidation/dirt, fine pitting and
// narrow abrasion streaks. No emissive pickup colours or external textures.
function weatheredTile(kind,size=128){
  const bytes=new Uint8Array(size*size*4)
  const seed=visualHash(kind)
  const palettes={
    steel:[[133,139,140],[122,73,46],[54,47,39]],
    polymer:[[138,151,146],[84,87,74],[182,184,170]],
    cell:[[59,65,65],[93,83,64],[131,136,130]],
  }
  const [base,worn,accent]=palettes[kind]
  for(let y=0;y<size;y++)for(let x=0;x<size;x++){
    const u=x/size,v=y/size
    const noise=(period,salt)=>mineralNoise(u*period,v*period,0,seed^salt,period)
    const cloud=noise(5,7),fine=noise(32,13),pit=noise(64,17)
    const abrasion=clamp((noise(16,29)-.66)*3)
    const stripe=Math.pow(Math.max(0,Math.cos((u*11+v*5)*Math.PI*2)),36)*abrasion
    const dirt=clamp((cloud-.38)*2.3+.23*(fine-.5))
    const stain=kind==="steel"?clamp((cloud-.43)*3.4):dirt*.65
    const mark=kind==="steel"?clamp((.3-pit)*1.8):stripe*.74
    for(let k=0;k<3;k++){
      let c=mix(base[k],worn[k],stain)
      c=mix(c,accent[k],mark)
      c+=18*(fine-.5)+12*(pit-.5)+stripe*16
      bytes[(y*size+x)*4+k]=Math.round(Math.max(0,Math.min(255,c)))
    }
    bytes[(y*size+x)*4+3]=255
  }
  const t=new THREE.DataTexture(bytes,size,size,THREE.RGBAFormat)
  t.colorSpace=THREE.SRGBColorSpace
  t.wrapS=t.wrapT=THREE.RepeatWrapping
  t.magFilter=THREE.LinearFilter
  t.minFilter=THREE.LinearMipmapLinearFilter
  t.generateMipmaps=true
  t.needsUpdate=true
  return t
}

export function createSalvageArt(){
  const steel=weatheredTile("steel"),polymer=weatheredTile("polymer"),cell=weatheredTile("cell")
  return {steel,polymer,cell,dispose(){steel.dispose();polymer.dispose();cell.dispose()}}
}

const standard=(color,metalness,roughness,map=null)=>new THREE.MeshStandardMaterial({
  color,metalness,roughness,...(map?{map}:{}),
})
function mesh(group,name,geometry,material,x=0,y=0,z=0){
  const m=new THREE.Mesh(geometry,material)
  m.name=name
  m.position.set(x,y,z)
  m.castShadow=true
  m.receiveShadow=true
  group.add(m)
  return m
}
function box(group,name,w,h,d,material,x,y,z){
  return mesh(group,name,new THREE.BoxGeometry(w,h,d),material,x,y,z)
}
function cylinder(group,name,r1,r2,h,material,x,y,z,segments=16,open=false){
  return mesh(group,name,new THREE.CylinderGeometry(r1,r2,h,segments,1,open),material,x,y,z)
}
function torus(group,name,radius,tube,material,x,y,z,segments=32){
  const m=mesh(group,name,new THREE.TorusGeometry(radius,tube,6,segments),material,x,y,z)
  m.rotation.x=-Math.PI/2
  return m
}
function rng(id){
  let seed=visualHash(id)
  return ()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
}

// Place each independently oriented piece on the local ground anchor.
function place(parent,part,x,z,yaw,tiltX=0,tiltZ=0,lift=.008){
  part.rotation.set(tiltX,yaw,tiltZ)
  part.position.set(x,0,z)
  const bounds=new THREE.Box3().setFromObject(part)
  part.position.y=lift-bounds.min.y
  parent.add(part)
}
const brokenOutline=[
  [-.50,-.42],[-.23,-.48],[-.12,-.39],[.09,-.50],[.48,-.35],
  [.42,-.09],[.28,.02],[.49,.18],[.38,.48],[.07,.39],[-.15,.50],[-.40,.36],[-.49,.12]
]
const moldedOutline=[[-.46,-.40],[-.26,-.50],[.08,-.50],[.23,-.36],[.46,-.40],
  [.48,-.11],[.32,.02],[.48,.27],[.27,.48],[-.02,.40],[-.22,.50],[-.48,.29],[-.38,.03]]
const shardOutline=[[-.48,-.30],[-.05,-.49],[.28,-.35],[.50,-.05],[.20,.12],
  [.28,.42],[-.19,.48],[-.43,.17]]
function plate(group,name,w,d,thickness,bevel,materials,holes=true,random=()=>.5){
  const shape=new THREE.Shape()
  const outline=name==="small_polymer_shard"?shardOutline:
    name==="shattered_polymer_housing"||name==="broken_plastic_cover"?moldedOutline:brokenOutline
  outline.forEach(([x,z],i)=>{
    const u=(x+(random()-.5)*.045)*w,v=(z+(random()-.5)*.045)*d
    if(i===0)shape.moveTo(u,v)
    else shape.lineTo(u,v)
  })
  shape.closePath()
  if(holes){
    for(const [x,z] of [[-.29,-.22],[.23,.23]]){
      const hole=new THREE.Path()
      hole.absarc(x*w,z*d,.012,0,Math.PI*2,true)
      shape.holes.push(hole)
    }
  }
  const geo=new THREE.ExtrudeGeometry(shape,{depth:thickness,steps:1,
    bevelEnabled:true,bevelSize:bevel,bevelThickness:bevel,bevelSegments:1,curveSegments:8})
  // ExtrudeGeometry's planar UVs are in metres: tile at a useful wear scale.
  const uv=geo.getAttribute("uv")
  for(let i=0;i<uv.count;i++)uv.setXY(i,uv.getX(i)*3,uv.getY(i)*3)
  geo.rotateX(-Math.PI/2)
  return mesh(group,name,geo,materials)
}
function fastener(group,material,x,y,z,r=.012){
  return cylinder(group,"hex_fastener",r,r,.011,material,x,y,z,6)
}

function scrapMetal(root,art,random){
  const steel=standard(0xffffff,.62,.76,art.steel)
  const rust=standard(0x74503a,.35,.87,art.steel)
  const edge=standard(0x8f9898,.67,.55)
  const dark=standard(0x45413b,.53,.88,art.steel)
  const sheet=new THREE.Group()
  plate(sheet,"torn_steel_sheet",.46,.33,.016,.004,steel,true,random)
  box(sheet,"bent_reinforcing_flange",.27,.058,.022,rust,-.075,.039,-.12).rotation.z=.08
  fastener(sheet,edge,-.09,.034,.07)
  fastener(sheet,edge,.12,.034,-.04)
  box(sheet,"exposed_shear_edge",.16,.013,.016,edge,.08,.024,.139).rotation.y=-.12
  place(root,sheet,-.13,.01,.2+random()*.7,.07,-.06)
  const angle=new THREE.Group()
  // A battered L-section with a torn foot and raised, riveted side.
  plate(angle,"broken_angle_foot",.32,.19,.02,.004,rust,true,random)
  box(angle,"angle_upright",.28,.10,.018,steel,0,.055,-.07).rotation.z=.10
  fastener(angle,dark,.072,.036,.025)
  fastener(angle,edge,-.095,.036,.02)
  place(root,angle,.19,.115,1.9+random()*.8,-.06,.04)
  const pipe=new THREE.Group()
  const outer=.055,inner=.039,length=.23
  const tube=cylinder(pipe,"open_steel_pipe",outer,outer,length,steel,0,0,0,12,true)
  tube.material.side=THREE.DoubleSide
  cylinder(pipe,"pipe_inner_wall",inner,inner,length,dark,0,0,0,12,true).material.side=THREE.DoubleSide
  for(const sign of [-1,1]){
    const rim=mesh(pipe,"broken_pipe_cut_end",new THREE.RingGeometry(inner,outer,12),edge,0,sign*length/2,0)
    rim.rotation.x=sign*Math.PI/-2
  }
  place(root,pipe,.13,-.20,random()*Math.PI,0,Math.PI/2+.09)
}

function polymerScrap(root,art,random){
  const shell=standard(0xb9c8bf,.04,.89,art.polymer)
  const neutral=standard(0xc2c1b1,.02,.89,art.polymer)
  const rib=standard(0x536763,.02,.91)
  const exposed=standard(0xc7cdc1,.0,.83)
  // Broken molded casing shells, with mounting holes and structural ribs.
  for(let i=0;i<2;i++){
    const piece=new THREE.Group(),w=i===0?.40:.29,d=i===0?.31:.25
    plate(piece,i===0?"shattered_polymer_housing":"broken_plastic_cover",w,d,.022,.006,
      i===0?shell:neutral,true,random)
    for(let j=0;j<3;j++){
      const r=box(piece,"molded_stiffening_rib",w*.58,.026,.013,rib,-w*.03,.032,(j-1)*d*.22)
      r.rotation.y=(j-1)*.12
    }
    box(piece,"snapped_mounting_lip",.028,.056,d*.53,i===0?shell:neutral,-w*.34,.034,-d*.03)
    box(piece,"chipped_plastic_edge",w*.27,.011,.011,exposed,w*.09,.028,d*.36).rotation.y=.15
    for(const x of [-.12,.08]){
      const scuff=box(piece,"abrasion_mark",w*.27,.002,.003,exposed,x*w,.029,-d*.22)
      scuff.rotation.y=.6+random()*.5
    }
    place(root,piece,i===0?-.13:.19,i===0?-.03:.075,(i===0?.3:1.1)+random()*.8,.08,-.10,i*.018+.008)
  }
  const fragment=new THREE.Group()
  plate(fragment,"small_polymer_shard",.16,.12,.019,.004,neutral,false,random)
  place(root,fragment,.18,-.20,random()*Math.PI)
}

function energyCell(root,art,random,quantity){
  const jacket=standard(0xffffff,.13,.79,art.cell)
  const metal=standard(0x6b777a,.66,.58)
  const black=standard(0x292e2d,.08,.86)
  const positive=standard(0xb99a4a,.64,.54)
  const band=standard(0xb69a45,.08,.76)
  const scuff=standard(0x87908a,.24,.59)
  for(let i=0;i<Math.min(quantity||1,3);i++){
    const cell=new THREE.Group()
    cylinder(cell,"weathered_energy_cell_body",.093,.093,.36,jacket,0,0,0,20)
    for(const sign of [-1,1]){
      cylinder(cell,"protective_end_cap",.106,.106,.046,black,0,sign*.181,0,18)
      cylinder(cell,"machined_terminal_collar",.084,.084,.024,metal,0,sign*.209,0,18)
      cylinder(cell,sign>0?"positive_terminal":"negative_terminal",sign>0?.035:.046,
        sign>0?.035:.046,.022,sign>0?positive:metal,0,sign*.229,0,12)
      cylinder(cell,"identification_band",.095,.095,.023,band,0,sign*.133,0,20)
    }
    // A rectangular insulated connector and visible small casing ribs.
    box(cell,"insulated_terminal_block",.051,.064,.046,black,.101,.148,0)
    box(cell,"brass_connector",.018,.022,.018,positive,.124,.164,0)
    for(let j=0;j<5;j++){
      const a=j*Math.PI*2/5
      const strip=box(cell,"protective_casing_rib",.018,.215,.031,black,Math.cos(a)*.089,0,Math.sin(a)*.089)
      strip.rotation.y=-a
    }
    const scratch=box(cell,"exposed_casing_scuff",.004,.065,.013,scuff,.096,-.051,.02)
    scratch.rotation.x=.35
    place(root,cell,(i-(Math.min(quantity||1,3)-1)/2)*.24,i*.09,
      .55+random()*2,0,Math.PI/2)
  }
}

function cablePath(group,name,material,points,radius){
  const curve=new THREE.CatmullRomCurve3(points.map(p=>new THREE.Vector3(...p)))
  return mesh(group,name,new THREE.TubeGeometry(curve,18,radius,7,false),material)
}
function copperWire(root,random,quantity){
  const copper=standard(0xb56d37,.73,.51)
  const bright=standard(0xd39b61,.7,.46)
  const insulation=standard(0x36332d,.02,.84)
  const tie=standard(0x71634d,.03,.91)
  const n=Math.min(quantity||1,2)
  for(let i=0;i<n;i++){
    const coil=new THREE.Group()
    for(let j=0;j<4;j++){
      torus(coil,j===3?"exposed_copper_turn":"coiled_cable",.105+j*.009,.010,j===3?copper:insulation,
        (random()-.5)*.013,.025+j*.012,0,28)
    }
    cablePath(coil,"insulated_loose_end",insulation,[[.09,.06,.08],[.15,.045,.14],[.21,.022,.14],[.24,.022,.10]],.011)
    cablePath(coil,"stripped_copper_end",bright,[[.24,.022,.10],[.27,.021,.078],[.29,.018,.05]],.006)
    cablePath(coil,"frayed_copper_strand",copper,[[.24,.022,.10],[.27,.029,.09],[.29,.026,.079]],.0028)
    const strap=box(coil,"bundle_tie",.026,.10,.034,tie,-.12,.055,0)
    strap.rotation.z=.24
    place(root,coil,(i-(n-1)/2)*.27,i*.11,random()*Math.PI*2)
  }
}

// Each node owns its geometry/materials; textures live for the surface.
// Geometry is deterministic for its identity and independent of game rules.
export function createSalvageMesh(node,art){
  if(!isSalvage(node.item_id))return null
  const root=new THREE.Group(),random=rng(node.id)
  root.name=node.item_id
  root.userData.salvageKind=node.item_id
  switch(node.item_id){
    case "scrap_metal":scrapMetal(root,art,random);break
    case "polymer_scrap":polymerScrap(root,art,random);break
    case "salvaged_energy_cell":energyCell(root,art,random,node.quantity);break
    case "copper_wire":copperWire(root,random,node.quantity);break
  }
  return root
}
