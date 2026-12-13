// Industrial interior archetype. Geometry is presentation only; the
// matching server-owned rectangles are in Core.World.StationInterior.
// Do not change the walkable boundary without changing both contracts.
export const REFINERY_ROOMS = Object.freeze([
  ["main_hangar", -25, 25, -35, 60],
  ["industrial_spine", -8, 8, -101, -35],
  ["operations_control", -36, -10, -65, -40],
  ["cargo_control", 10, 36, -65, -40],
  ["processing_deck", -36, -10, -96, -71],
  ["transit_office", 10, 36, -96, -71],
  ["shuttle_bay", -22, 22, -126, -103],
  ["operations_control", -10.5, -7.5, -57, -47],
  ["cargo_control", 7.5, 10.5, -57, -47],
  ["processing_deck", -10.5, -7.5, -89, -79],
  ["transit_office", 7.5, 10.5, -89, -79],
  ["shuttle_bay", -6, 6, -104, -100],
].map(Object.freeze))

export const stationLayout = stationId =>
  stationId === "sol:surface:earth:arrival_site" ? "surface" :
    stationId === "sol:base:earth" ? "refinery" : "starbase"

export function refineryRoomAt(x, z) {
  return REFINERY_ROOMS.find(([, l, r, b, f]) =>
    x >= l && x <= r && z >= b && z <= f)?.[0] ?? null
}

// Partition the union of the walkable rectangles. Build only outer edges;
// shared room thresholds remain open. No coplanar overlapping floor slabs.
export function refineryGeometry() {
  const xs = [...new Set(REFINERY_ROOMS.flatMap(r => r.slice(1, 3)))].sort((a,b) => a-b)
  const zs = [...new Set(REFINERY_ROOMS.flatMap(r => r.slice(3, 5)))].sort((a,b) => a-b)
  const inside = (i,j) => i >= 0 && j >= 0 && i < xs.length-1 && j < zs.length-1 &&
    Boolean(refineryRoomAt((xs[i]+xs[i+1])/2, (zs[j]+zs[j+1])/2))
  const floors = [], edges = []
  for (let j=0; j<zs.length-1; j++) {
    // Coalesce contiguous horizontal floor cells.
    let start = null
    for (let i=0; i<xs.length; i++) {
      if (inside(i,j)) {
        if (start === null) start = i
        const l=xs[i], r=xs[i+1], b=zs[j], f=zs[j+1]
        if (!inside(i-1,j)) edges.push({axis:"z", fixed:l, from:b, to:f, side:-1})
        if (!inside(i+1,j)) edges.push({axis:"z", fixed:r, from:b, to:f, side:1})
        if (!inside(i,j-1)) edges.push({axis:"x", fixed:b, from:l, to:r, side:-1})
        if (!inside(i,j+1)) edges.push({axis:"x", fixed:f, from:l, to:r, side:1})
      } else if (start !== null) {
        floors.push([xs[start], xs[i], zs[j], zs[j+1]])
        start = null
      }
    }
  }
  // Merge contiguous boundary segments to reduce mesh count.
  edges.sort((a,b) => a.axis.localeCompare(b.axis) || a.fixed-b.fixed ||
    a.side-b.side || a.from-b.from)
  const walls = []
  for (const edge of edges) {
    const prev = walls.at(-1)
    if (prev && prev.axis === edge.axis && prev.fixed === edge.fixed &&
        prev.side === edge.side && prev.to === edge.from) prev.to = edge.to
    else walls.push({...edge})
  }
  return {floors, walls}
}

export function buildForwardRefinery(interior) {
  const T = interior.THREE
  const group = new T.Group()
  group.name = "SpaceNova / Earth / Orbital refinery"
  group.userData.nonInteractive = true
  interior.node = group
  interior.scene.add(group)
  const material = (color, basic=false, extra={}) => {
    const m = basic ? new T.MeshBasicMaterial({color,...extra}) :
      new T.MeshStandardMaterial({color, metalness:0.48, roughness:0.74,...extra})
    interior.materials.push(m)
    return m
  }
  const deck=material(0x43484a), steel=material(0x343d44), beam=material(0x687078)
  const dark=material(0x22282c), ochre=material(0xb98936), hazard=material(0xf3be42,true)
  const lamp=material(0xc3ddf2,true), screen=material(0x50b6ce,true)
  const glass=material(0x81c0d2,false,{transparent:true,opacity:0.24,depthWrite:false})
  const add=(geometry,surface,x,y,z,rotation=null)=>{
    interior.geometries.push(geometry)
    const mesh=new T.Mesh(geometry,surface)
    mesh.position.set(x,y,z)
    if(rotation) mesh.rotation.set(...rotation)
    group.add(mesh)
    return mesh
  }
  const box=(w,h,d,m,x,y,z)=>add(new T.BoxGeometry(w,h,d),m,x,y,z)
  const tube=(r,h,m,x,y,z,rotation=null)=>add(
    new T.CylinderGeometry(r,r,h,12),m,x,y,z,rotation)
  const sign=(label,x,y,z,width=13,yaw=0)=>{
    interior.signTexts.push(label)
    if(typeof document==="undefined" || !T.CanvasTexture || !T.PlaneGeometry) return
    const canvas=document.createElement("canvas")
    canvas.width=768;canvas.height=160
    const ctx=canvas.getContext("2d")
    if(!ctx)return
    ctx.fillStyle="#192127";ctx.fillRect(0,0,768,160)
    ctx.strokeStyle="#eab950";ctx.lineWidth=8;ctx.strokeRect(6,6,756,148)
    ctx.fillStyle="#edf4f6";ctx.font="bold 54px monospace";ctx.textAlign="center"
    ctx.fillText(label,384,100,720)
    const texture=new T.CanvasTexture(canvas)
    texture.colorSpace=T.SRGBColorSpace
    interior.textures.push(texture)
    const m=material(0xffffff,true,{map:texture,side:T.DoubleSide})
    add(new T.PlaneGeometry(width,width*160/768),m,x,y,z,[0,yaw,0])
  }
  const {floors,walls}=refineryGeometry()
  for(const [l,r,b,f] of floors){
    box(r-l,1.5,f-b,deck,(l+r)/2,-5.5,(b+f)/2)
    box(r-l,1.2,f-b,dark,(l+r)/2,14.6,(b+f)/2)
  }
  for(const {axis,fixed,from,to,side} of walls){
    const length=to-from, mid=(from+to)/2
    // Tanks and cargo are visible through a protected industrial window,
    // but lie outside the server's walkable footprint.
    const window=axis==="z" && (fixed===-36 || fixed===36) && to<=-40
    const put=(h,m,y)=>{
      if(axis==="z")box(1,h,length,m,fixed+side*0.5,y,mid)
      else box(length,h,1,m,mid,y,fixed+side*0.5)
    }
    if(window){
      put(5,steel,-2.25);put(9,glass,4.75);put(4.5,steel,11.5)
    }else put(18.75,steel,4.625)
  }
  // Low, compact industrial hangar; visible lane markings and roof gantries.
  for(const x of [-20,20]){
    box(0.5,0.04,83,hazard,x,-4.70,12)
    for(let z=-27;z<=55;z+=13){
      box(0.65,0.04,3,dark,x,-4.66,z)
    }
  }
  for(const z of [-26,-6,14,34,54]){
    box(50,0.8,1.6,beam,0,12.8,z)
    for(const x of [-15,0,15])box(9,0.24,0.8,lamp,x,12.25,z)
  }
  for(const x of [-21,21]){
    tube(0.65,82,ochre,x,10.4,11,[Math.PI/2,0,0])
  }
  sign("EARTH FORWARD REFINERY",0,9,-34.7,26)
  sign("SURFACE TRANSIT",14,8,24,15)
  sign("ORBITAL BERTH",0,8,59.7,18,Math.PI)
  // Utility conduit along the ceiling, clear of all walking and portals.
  for(const x of [-6,6]){
    tube(0.4,65,ochre,x,11.8,-67.5,[Math.PI/2,0,0])
    box(0.35,0.04,64,hazard,x,-4.70,-68)
  }
  for(const z of [-43,-57,-71,-85,-98])
    box(11,0.25,0.8,lamp,0,12.3,z)
  sign("OPERATIONS", -8,7,-52,10,Math.PI/2)
  sign("CARGO CONTROL",8,7,-52,11,-Math.PI/2)
  sign("PROCESSING", -8,7,-84,10,Math.PI/2)
  sign("TRANSIT OFFICE",8,7,-84,11,-Math.PI/2)
  sign("SHUTTLE BAY",0,8,-100.8,12)
  sign("BOARD AT TRANSIT DESK",0,7,-125.8,22)
  // Place visual equipment beyond the walkable perimeter, behind glass.
  for(const z of [-49,-59,-78,-89]){
    tube(2.7,12,beam,-40,1.25,z)
    tube(2.9,0.5,ochre,-40,6.4,z)
    tube(0.65,12,ochre,-43,2,z)
    box(6,4,6,dark,40,-2.75,z)
    box(5.7,0.35,5.7,ochre,40,-0.55,z)
    box(5.5,3,5.5,beam,40,1.2,z)
  }
  box(14,1,61,dark,-42,-5.25,-69)
  box(14,1,61,dark,42,-5.25,-69)
  // Wall-mounted control screens, not collision obstacles in the walking area.
  for(const [x,z,yaw] of [[-35.85,-52,Math.PI/2],[35.85,-84,-Math.PI/2]]){
    const panel=box(8,3,0.18,screen,x,3,z)
    panel.rotation.y=yaw
  }
  for(const z of [-111,-122]){
    box(35,0.25,1.2,lamp,0,12.3,z)
    box(28,0.05,0.5,hazard,0,-4.69,z)
  }
  const ambient=new T.HemisphereLight(0xdce8f4,0x30281b,1.8)
  const overhead=new T.DirectionalLight(0xe8f1ff,2.2)
  overhead.position.set(-12,20,17)
  for(const light of [ambient,overhead]){
    interior.scene.add(light);interior.lights.push(light)
  }
}
