// Procedural Earth development terrain. Bounded local tile pool, with
// vertices and ground sampling matching the authoritative Core height field.
import {createGatewayArt,gatewayContract} from "./ai3d_gateway_art.mjs"
import {GRID_STEP, terrainVertex, TERRAIN_COVERAGE_HALF_M} from "./earth_terrain.mjs"
import {geographicTrees} from "./earth_vegetation.mjs"
import {createEarthTreeRenderer} from "./earth_tree_renderer.mjs"
import {surfaceViewSpec} from "./surface_view_distance.mjs"
import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"
import {facadePlan,facadeStyle} from "./surface_facade.mjs"
import {surfaceSitePlan} from "./surface_site_art.mjs"
import {surfaceOfficeArt} from "./surface_office_art.mjs"
import {installEarthMaterials} from "./earth_materials.mjs"
import {installArchitectureMaterials,architectureModel,scaleBoxUvs,SURFACE_TILE_M} from "./earth_architecture_materials.mjs"
import {utilityPanelPlan,PANEL} from "./surface_utility_panels.mjs"
import {buildingFloorPlan} from "./surface_building_art.mjs"
import {surfacePadPlan,padInstanceGroups,siteSurfaceMaterial,PAD_HALF_M,PAD_THICKNESS_M} from "./surface_pad_art.mjs"
export const SURFACE_ID = "sol:surface:earth:arrival_site"
export const SURFACE_HALF_M = TERRAIN_COVERAGE_HALF_M
export const TILE_M = 500
const GRID = SURFACE_HALF_M * 2 / TILE_M
const RING = 3

export function surfaceTiles(x, z, ring = RING) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isInteger(ring) || ring < 3 || ring > 8) return []
  const cell = value => Math.max(0, Math.min(GRID - 1,
    Math.floor((value + SURFACE_HALF_M) / TILE_M)))
  const cx = cell(x), cz = cell(z), tiles = []
  for (let j = Math.max(0, cz - ring); j <= Math.min(GRID - 1, cz + ring); j++) {
    for (let i = Math.max(0, cx - ring); i <= Math.min(GRID - 1, cx + ring); i++) {
      tiles.push({i, j, x: -SURFACE_HALF_M + (i + .5) * TILE_M,
        z: -SURFACE_HALF_M + (j + .5) * TILE_M})
    }
  }
  return tiles
}

// All tiles use the same world-grid samples and triangle diagonal. Normals
// use neighboring samples even at tile edges, eliminating lighting seams.
export function terrainTileData(tile) {
  const n = TILE_M / GRID_STEP, side = n + 1
  const positions = new Float32Array(side * side * 3)
  const normals = new Float32Array(positions.length)
  const colors = new Float32Array(positions.length)
  const indices = new Uint16Array(n*n*6)
  for (let j=0; j<=n; j++) {
    for (let i=0; i<=n; i++) {
      const lx = i*GRID_STEP - TILE_M/2, lz = j*GRID_STEP - TILE_M/2
      const x = tile.x + lx, z = tile.z + lz, h = terrainVertex(x,z)
      const dx = (terrainVertex(x+GRID_STEP,z)-terrainVertex(x-GRID_STEP,z))/(2*GRID_STEP)
      const dz = (terrainVertex(x,z+GRID_STEP)-terrainVertex(x,z-GRID_STEP))/(2*GRID_STEP)
      const length = Math.hypot(dx,1,dz)
      const k = (j*side+i)*3
      positions.set([lx,h,lz],k)
      normals.set([-dx/length,1/length,-dz/length],k)
      // Blend meadow, soil and exposed rock using the common height field.
      const rock = Math.max(0,Math.min(1,(Math.hypot(dx,dz)-.32)*1.7))
      const shade = .92 + .08*Math.sin(x/19)*Math.cos(z/23)
      const grass = [Math.max(.08,Math.min(.43,.20+.0002*h)),Math.max(.14,Math.min(.48,.34+.0001*h)),.105]
      const stone = [.37,.32,.26]
      for(let c=0;c<3;c++) colors[k+c]=(grass[c]*(1-rock)+stone[c]*rock)*shade
    }
  }
  let k=0
  for(let j=0;j<n;j++) for(let i=0;i<n;i++){
    const a=j*side+i,b=a+1,c=a+side,d=c+1
    indices.set([a,c,b,b,c,d],k);k+=6
  }
  return {positions,normals,colors,indices}
}

// Sparse, repeatable vegetation. These are decorative meshes only, not
// harvestable entities or collision obstacles. Do not plant on the pad.
export function terrainTrees(tile) { return geographicTrees(tile) }

export function buildEarthSurface(interior) {
  const T = interior.THREE
  const group = new T.Group()
  group.name = "SpaceNova / Earth surface arrival"
  group.userData.nonInteractive = true
  interior.node = group
  interior.scene.add(group)
  const material = (color, basic = false) => {
    const m = basic ? new T.MeshBasicMaterial({color}) :
      new T.MeshStandardMaterial({color, roughness: .95})
    interior.materials.push(m)
    return m
  }
  const terrainMaterial = new T.MeshStandardMaterial({vertexColors:true,roughness:1})
  interior.materials.push(terrainMaterial)
  const surfaceMaterials=installEarthMaterials(T,terrainMaterial,{lowPower:interior.lowPower})
  const architecture = installArchitectureMaterials(T,
    {lowPower:interior.lowPower,data:interior.architecturePack})
  // Shared across the pad, the site paving and the restricted apron. The
  // installer owns these materials and their textures; never hand them to
  // interior.materials, which would dispose them a second time.
  const surfaceMaterial = name => (name ? architecture.material(name) : null)
  const steel = material(0x455a65)
  const blue = material(0x357ea5)
  const ground = -4.75
  const pool = []
  const padInstances = []
  const addSlot = () => {
    const geometry = new T.BufferGeometry()
    const mesh = new T.Mesh(geometry,terrainMaterial)
    mesh.visible = false
    group.add(mesh)
    const slot = {mesh,key:null}
    pool.push(slot)
    return slot
  }
  const vegetation=createEarthTreeRenderer(T,group,{lowPower:interior.lowPower,ground,parseGltf:interior.parseGltf})
  // Instance buffers need explicit disposal in addition to geometry/materials.
  interior.disposeSurface = () => {
    surfaceMaterials.dispose()
    architecture.dispose()
    vegetation.dispose()
    for (const mesh of padInstances) mesh.dispose()
    padInstances.length = 0
    for (const slot of pool) slot.mesh.geometry.dispose()
    pool.length = 0
  }
  const box = (w,h,d,m,x,y,z) => {
    const g = new T.BoxGeometry(w,h,d)
    const mesh = new T.Mesh(g,m)
    interior.geometries.push(g); mesh.position.set(x,y,z); group.add(mesh)
    return mesh
  }
  // The server sends the exact surveyed collision wall rectangles as boxes.
  // The ground offset is the same one used by terrain tiles; no local layout
  // or dimensions are invented. Roofs are overhead, not horizontal colliders.
  const structureWall = material(0x72848f)
  const structureRoof = material(0x354a58)
  const facadeMaterials = new Map()
  const facadeMaterial = (color,basic=false) => {
    const key = color+":"+basic
    if (!facadeMaterials.has(key)) facadeMaterials.set(key,material(color,basic))
    return facadeMaterials.get(key)
  }
  const structureGroup = new T.Group()
  group.add(structureGroup)
  const legacySite = []
  const gateway = createGatewayArt(interior,group,ground,ready=>{
    structureGroup.visible = !ready
    for(const node of legacySite)node.visible = !ready
  })
  let lastStructureInput = null, structureKey = ""
  const clearStructures = () => {
    for (const child of [...structureGroup.children]) {
      structureGroup.remove(child)
      // Clones of the shared utility model borrow its geometry and materials;
      // the single source disposes them once on scene exit.
      if (child.userData.sharedModel) continue
      child.traverse(node => node.geometry?.dispose())
      if (child.userData.facadeSign) {
        child.material.map?.dispose()
        child.material.dispose()
      }
    }
  }
  // One shared utility-panel model per scene. Clones are positioned per
  // facility; a missing, malformed or unparseable model is not an error, and
  // every building still shows a panel built from simple geometry.
  const panelModel = {root: null}
  let panelsDisposed = false
  const disposePanelModel = () => {
    const root = panelModel.root
    panelModel.root = null
    if (!root) return
    const geometries = new Set(), materials = new Set(), textures = new Set()
    root.traverse(node => {
      if (node.geometry) geometries.add(node.geometry)
      for (const entry of (Array.isArray(node.material) ? node.material : [node.material])) {
        if (!entry) continue
        materials.add(entry)
        for (const value of Object.values(entry)) if (value?.isTexture) textures.add(value)
      }
    })
    for (const item of [...geometries, ...materials, ...textures]) item.dispose()
  }
  // Fit the prop to the planned panel size without distorting it: one uniform
  // scale, centred horizontally with its base on the mounting height.
  const fitPanelModel = root => {
    root.updateMatrixWorld(true)
    const bounds = new T.Box3().setFromObject(root)
    const size = bounds.getSize(new T.Vector3())
    if (!(size.x > 0 && size.y > 0 && size.z > 0)) throw Error("Empty utility panel model")
    const scale = Math.min(PANEL.width_m/size.x, PANEL.height_m/size.y, PANEL.depth_m/size.z)
    const centre = bounds.getCenter(new T.Vector3())
    // Preserve the source scene's own root transform. Centre in a separate
    // wrapper before scaling, rather than overwriting imported transforms.
    const holder = new T.Group()
    const offset = new T.Group()
    offset.position.set(-centre.x, -bounds.min.y, -centre.z)
    offset.add(root)
    holder.add(offset)
    holder.scale.setScalar(scale)
    const mount = new T.Group()
    mount.add(holder)
    return mount
  }
  const fallbackPanel = plan => {
    const holder = new T.Group()
    const body = new T.Mesh(new T.BoxGeometry(plan.width_m,plan.height_m,plan.depth_m),
      facadeMaterial(0x6d7478))
    body.position.set(0,plan.height_m/2,0)
    holder.add(body)
    const door = new T.Mesh(new T.BoxGeometry(plan.width_m*.72,plan.height_m*.54,.06),
      facadeMaterial(0x2f3b40))
    door.position.set(0,plan.height_m*.56,plan.depth_m/2+.03)
    holder.add(door)
    return holder
  }
  const disposeTerrain = interior.disposeSurface
  interior.disposeSurface = () => {
    panelsDisposed = true
    gateway.dispose()
    clearStructures()
    disposePanelModel()
    disposeTerrain()
  }
  const texturedBox = (b, name) => {
    const geometry = new T.BoxGeometry(b.width_m,b.height_m,b.depth_m)
    if (name) {
      const uv = geometry.getAttribute("uv")
      scaleBoxUvs(uv.array,b.width_m,b.height_m,b.depth_m,SURFACE_TILE_M[name])
      uv.needsUpdate = true
    }
    return geometry
  }
  const applyStructures = input => {
    const publicBoxes = surfaceStructureBoxes(input)
    gateway.updateDoors(publicBoxes.filter(b=>b.kind==="door"))
    const boxes = publicBoxes.filter(b=>b.kind!=="door")
    const contract = gatewayContract(boxes)
    gateway.apply(contract)
    const key = JSON.stringify(boxes) + "|" + (panelModel.root ? "model" : "fallback")
    if (key === structureKey) return
    structureKey = key
    clearStructures()
    for (const b of boxes) {
      const style = facadeStyle(b.facility_id)
      const name = style && (b.kind === "wall" || b.kind === "roof") ? "corrugated_iron" : null
      const surface = surfaceMaterial(name) ?? (b.kind === "roof" ? structureRoof :
        b.kind === "counter" || b.kind === "workstation" ? facadeMaterial(0x344e54) :
        style ? facadeMaterial(style.shell) : structureWall)
      const mesh = new T.Mesh(texturedBox(b,name),surface)
      mesh.userData.facilityId = b.facility_id
      mesh.userData.structureKind = b.kind
      mesh.position.set(b.x,ground+b.base_m+b.height_m/2,b.z)
      structureGroup.add(mesh)
    }
    // The AI3D exterior-only authority publishes solid footprints, not legacy wall plans.
    if (contract) return
    for (const p of buildingFloorPlan(boxes)) {
      const mesh = new T.Mesh(texturedBox(p,"concrete"),surfaceMaterial("concrete"))
      mesh.userData.facilityId = p.facility_id
      mesh.userData.structureKind = "floor"
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    for (const p of surfaceSitePlan(boxes)) {
      const surfaceName = siteSurfaceMaterial(p.role)
      const surface = surfaceMaterial(surfaceName)
      const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
      if (surface) {
        scaleBoxUvs(geometry.getAttribute("uv").array,p.width_m,p.height_m,p.depth_m,
          SURFACE_TILE_M[surfaceName])
        geometry.getAttribute("uv").needsUpdate = true
      }
      const mesh = new T.Mesh(geometry,surface ?? facadeMaterial(p.color,
        p.role === "edge" || p.role === "guide" || p.role === "hazard"))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    for (const p of surfaceOfficeArt(boxes)) {
      // Shared footprint floor replaces the older office-only flat slab.
      if (p.role === "floor") continue
      const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
      const mesh = new T.Mesh(geometry,facadeMaterial(p.color,p.basic))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    const {parts,signs} = facadePlan(boxes)
    for (const p of parts) {
      const style = facadeStyle(p.facility_id)
      const color = p.color ?? (p.role === "glazing" ? 0x315968 :
        p.role === "industrial" ? 0x59615e : style.trim)
      const name = ["industrial","loading_bay_panel"].includes(p.role) ? "corrugated_iron" : null
      const mesh = new T.Mesh(texturedBox(p,name),
        surfaceMaterial(name) ?? facadeMaterial(color,p.basic ?? false))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    for (const plan of utilityPanelPlan(boxes)) {
      const node = panelModel.root ? panelModel.root.clone(true) : fallbackPanel(plan)
      node.position.set(plan.x,ground+plan.base_m,plan.z)
      node.rotation.y = plan.yaw
      node.userData.sharedModel = Boolean(panelModel.root)
      node.userData.utilityPanel = plan.facility_id
      structureGroup.add(node)
    }
    if (typeof document !== "undefined" && T.CanvasTexture && T.PlaneGeometry) {
      for (const s of signs) {
        const canvas = document.createElement("canvas")
        canvas.width=1024; canvas.height=192
        const ctx=canvas.getContext("2d")
        if (!ctx) continue
        ctx.fillStyle="#15272e";ctx.fillRect(0,0,1024,192)
        ctx.fillStyle="#"+s.color.toString(16).padStart(6,"0")
        ctx.fillRect(0,0,1024,10);ctx.fillRect(0,182,1024,10)
        ctx.font="bold 54px sans-serif";ctx.textAlign="center"
        ctx.fillText(s.text,512,120,980)
        const texture=new T.CanvasTexture(canvas)
        texture.colorSpace=T.SRGBColorSpace
        const m=new T.MeshBasicMaterial({map:texture,side:T.DoubleSide})
        const mesh=new T.Mesh(new T.PlaneGeometry(s.width,s.height),m)
        mesh.userData.facadeSign=true
        mesh.position.set(s.x,ground+s.y,s.z)
        mesh.rotation.y=s.yaw
        structureGroup.add(mesh)
      }
    }
  }
  interior.setSurfaceStructures = input => {
    if (input === lastStructureInput) return
    lastStructureInput = input
    applyStructures(input)
  }
  const panelSource = architectureModel("utility_box_01",interior.architecturePack)
  if (panelSource && typeof interior.parseGltf === "function" && typeof atob === "function") {
    Promise.resolve()
      .then(() => interior.parseGltf(
        Uint8Array.from(atob(panelSource.base64),c=>c.charCodeAt(0)).buffer))
      .then(gltf => {
        if (!gltf?.scene) return
        panelModel.root = fitPanelModel(gltf.scene)
        // A scene exit during the parse must not leave the model attached.
        if (panelsDisposed) { disposePanelModel(); return }
        applyStructures(lastStructureInput)
      })
      .catch(error => console.warn("SpaceNova utility panel model failed to load",error))
  }
  // Arrival pad. The 84 x 84 footprint, the 0.12 slab thickness and the
  // authoritative terrain elevation are unchanged; only the surface treatment
  // is new. UVs are scaled to world metres so the paving tiles at slab scale
  // instead of stretching one texture across the whole pad.
  const beforeLegacySite = new Set(group.children)
  const padSize = PAD_HALF_M * 2
  const padGeometry = new T.BoxGeometry(padSize,PAD_THICKNESS_M,padSize)
  const padSurface = surfaceMaterial("concrete")
  if (padSurface) {
    scaleBoxUvs(padGeometry.getAttribute("uv").array,padSize,PAD_THICKNESS_M,padSize,
      SURFACE_TILE_M.concrete)
    padGeometry.getAttribute("uv").needsUpdate = true
  }
  interior.geometries.push(padGeometry)
  const padMesh = new T.Mesh(padGeometry,padSurface)
  padMesh.position.set(0,ground+PAD_THICKNESS_M/2,0)
  group.add(padMesh)
  // Flush pad decals: slab seams, perimeter, guidance, passenger safety
  // markings, the asphalt freight service lane and low-profile edge markers.
  // Nothing here is a collider and nothing exceeds the decal relief budget.
  const decalMaterials = new Map()
  const decalMaterial = p => {
    const surface = surfaceMaterial(p.material)
    if (surface) return surface
    const key = p.color + ":" + p.basic
    if (!decalMaterials.has(key)) decalMaterials.set(key,material(p.color,p.basic))
    return decalMaterials.get(key)
  }
  const decalGeometry = p => {
    const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
    if (p.material && surfaceMaterial(p.material)) {
      scaleBoxUvs(geometry.getAttribute("uv").array,p.width_m,p.height_m,p.depth_m,
        SURFACE_TILE_M[p.material])
      geometry.getAttribute("uv").needsUpdate = true
    }
    interior.geometries.push(geometry)
    return geometry
  }
  const decalY = p => ground + p.base_m + p.height_m / 2
  const {instanced,single} = padInstanceGroups(surfacePadPlan({lowPower:interior.lowPower}))
  for (const members of instanced) {
    const geometry = decalGeometry(members[0])
    const surface = decalMaterial(members[0])
    if (typeof T.InstancedMesh === "function" && typeof T.Matrix4 === "function") {
      const mesh = new T.InstancedMesh(geometry,surface,members.length)
      const matrix = new T.Matrix4()
      members.forEach((p,index) => {
        matrix.makeTranslation(p.x,decalY(p),p.z)
        mesh.setMatrixAt(index,matrix)
      })
      mesh.instanceMatrix.needsUpdate = true
      padInstances.push(mesh)
      group.add(mesh)
      continue
    }
    for (const p of members) {
      const mesh = new T.Mesh(geometry,surface)
      mesh.position.set(p.x,decalY(p),p.z)
      group.add(mesh)
    }
  }
  for (const p of single) {
    if (p.text) {
      if (typeof document === "undefined" || !T.CanvasTexture || !T.PlaneGeometry) continue
      const canvas = document.createElement("canvas")
      canvas.width = 2048; canvas.height = 256
      const ctx = canvas.getContext("2d")
      if (!ctx) continue
      ctx.clearRect(0,0,2048,256)
      ctx.fillStyle = "rgba(232,241,242,0.82)"
      ctx.font = "bold 168px sans-serif"; ctx.textAlign = "center"
      ctx.textBaseline = "middle"
      ctx.fillText(p.text,1024,140,1960)
      const texture = new T.CanvasTexture(canvas)
      texture.colorSpace = T.SRGBColorSpace
      interior.textures.push(texture)
      const m = new T.MeshBasicMaterial({map:texture,transparent:true,depthWrite:false})
      interior.materials.push(m)
      const g = new T.PlaneGeometry(p.width_m,p.depth_m)
      interior.geometries.push(g)
      const mesh = new T.Mesh(g,m)
      mesh.rotation.x = -Math.PI / 2
      mesh.position.set(p.x,ground+p.base_m+p.height_m,p.z)
      group.add(mesh)
      continue
    }
    const mesh = new T.Mesh(decalGeometry(p),decalMaterial(p))
    mesh.position.set(p.x,decalY(p),p.z)
    group.add(mesh)
  }
  // Open-air return terminal. Keep all substantial equipment above the
  // shared walking plane rather than implying unsupported obstacle physics.
  box(14,.8,10,steel,0,5.7,-4)
  box(12,.3,1,blue,0,5.1,0.8)
  interior.signTexts.push("EARTH ARRIVAL / RETURN SHUTTLE")
  if (typeof document !== "undefined" && T.CanvasTexture && T.PlaneGeometry) {
    const canvas = document.createElement("canvas")
    canvas.width = 1024; canvas.height = 192
    const ctx = canvas.getContext("2d")
    if (ctx) {
      ctx.fillStyle="#19394c"; ctx.fillRect(0,0,1024,192)
      ctx.fillStyle="#ffffff"; ctx.font="bold 56px sans-serif"; ctx.textAlign="center"
      ctx.fillText("EARTH  /  RETURN SHUTTLE",512,118,970)
      const texture = new T.CanvasTexture(canvas)
      texture.colorSpace = T.SRGBColorSpace
      interior.textures.push(texture)
      const m = new T.MeshBasicMaterial({map:texture,side:T.DoubleSide})
      interior.materials.push(m)
      const g = new T.PlaneGeometry(14,2.625)
      interior.geometries.push(g)
      const sign = new T.Mesh(g,m); sign.position.set(0,7.1,1.2); group.add(sign)
    }
  }
  legacySite.push(...group.children.filter(node=>!beforeLegacySite.has(node)))
  const ambient = new T.HemisphereLight(0xb9dcff,0x456038,2.0)
  const sun = new T.DirectionalLight(0xfff1d0,2.7)
  sun.position.set(-120,250,70)
  for (const light of [ambient,sun]) {
    interior.scene.add(light); interior.lights.push(light)
  }
  let previous = null
  let ring = 3
  interior.setSurfaceViewDistance = value => {
    ring = surfaceViewSpec(value, interior.lowPower).ring
  }
  interior.updateSurface = pose => {
    gateway.animateDoors(performance.now())
    const x = pose?.x ?? 0, z = pose?.z ?? 0
    const tiles = surfaceTiles(x,z,ring)
    const key = ring+":"+tiles.map(t=>t.i+":"+t.j).join(",")
    vegetation.update(x,z,tiles,ring*TILE_M)
    if (key === previous) return
    previous = key
    const wanted = new Set(tiles.map(t=>t.i+":"+t.j))
    for(const slot of pool){
      if(!wanted.has(slot.key)){slot.key=null;slot.mesh.visible=false}
    }
    for(const tile of tiles){
      const id=tile.i+":"+tile.j
      if(pool.some(slot=>slot.key===id))continue
      const slot=pool.find(slot=>slot.key===null) || addSlot()
      const data=terrainTileData(tile)
      const geometry=slot.mesh.geometry
      // Keep a fixed allocation per mesh; update existing buffers on reuse.
      for(const [name,array] of [["position",data.positions],["normal",data.normals],["color",data.colors]]){
        const attr=geometry.getAttribute(name)
        if(attr){attr.array.set(array);attr.needsUpdate=true}
        else geometry.setAttribute(name,new T.BufferAttribute(array,3))
      }
      if(!geometry.index)geometry.setIndex(new T.BufferAttribute(data.indices,1))
      geometry.computeBoundingSphere()
      slot.key=id
      slot.mesh.position.set(tile.x,ground,tile.z)
      slot.mesh.visible=true
    }
    // Release unused GPU buffers when the view distance is reduced or the
    // pilot approaches the edge of the verified local terrain.
    for(let i=pool.length-1;i>=0;i--){
      const slot=pool[i]
      if(slot.key!==null)continue
      group.remove(slot.mesh)
      slot.mesh.geometry.dispose()
      pool.splice(i,1)
    }
  }
  interior.updateSurface({x:0,z:0})
}
