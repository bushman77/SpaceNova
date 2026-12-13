import {EARTH_TREE_MODELS} from "./earth_tree_models_data.mjs"
import {geographicTrees,treeLodPlan,treeLodProfile} from "./earth_vegetation.mjs"

const types=["pine","fir"]
const tiers=["near","mid","cross","far"]
export function treePackStatus(pack){
  const valid=(record,limit)=>typeof record?.base64==="string"&&record.base64.length>0&&record.base64.length<=limit
  return Object.fromEntries(types.map(type=>[type,{
    near:valid(pack?.models?.[type],12*1024*1024),
    mid:valid(pack?.middle?.[type],Math.ceil(4*1024*1024/3)*4),
    impostor:valid(pack?.impostors?.[type],3*1024*1024)&&
      pack.impostors[type].width===512&&pack.impostors[type].height===512&&
      pack.impostors[type].base64.startsWith("iVBORw0KGgo")
  }]))
}
// A lower alpha threshold retains thin conifer needles lost during map
// downsampling. Do not change the opaque bark or dead-branch materials.
export function tuneFoliageMaterial(T,material){
  if(!material?.map||!(material.alphaTest>0))return false
  material.alphaTest=Math.min(material.alphaTest,.28)
  material.side=T.DoubleSide
  material.metalness=0
  if(material.color)material.color.multiplyScalar(1.12)
  material.needsUpdate=true
  return true
}
// Mobile forest geometry needs only one diffuse/alpha texture per part.
// Avoid physical material extensions and lighting-dependent shader paths
// on mobile GPUs; preserve the original glTF texture/UV transform exactly.
export function createMobileTreeMaterial(T,material){
  const map=material?.map,image=map?.image
  if(!map?.isTexture||!image||!(image.width>0)||!(image.height>0))
    throw Error("Tree part has no decoded base-color texture: "+(material?.name||"unnamed"))
  const replacement=new T.MeshBasicMaterial({
    map,color:material.color?.clone()??new T.Color(0xffffff),
    vertexColors:Boolean(material.vertexColors),
    alphaTest:material.alphaTest>0?Math.min(material.alphaTest,.28):0,
    side:material.alphaTest>0?T.DoubleSide:material.side,
    transparent:false,depthWrite:true,toneMapped:false,fog:true
  })
  replacement.name=(material.name||"tree")+" / mobile diffuse"
  return replacement
}
// The offline orthographic render spans 1.08 times the real tree height.
export const IMPOSTOR_SPAN=1.08
export function billboardYaw(treeX,treeZ,viewerX,viewerZ){
  return Math.atan2(viewerX-treeX,viewerZ-treeZ)
}
export function impostorGeometry(T,crossed=false){
  const span=IMPOSTOR_SPAN,h=span/2
  const positions=[-h,.5-h,0,h,.5-h,0,h,.5+h,0,-h,.5+h,0]
  const uv=[0,0,1,0,1,1,0,1],indices=[0,1,2,0,2,3]
  if(crossed){
    positions.push(0,.5-h,h,0,.5-h,-h,0,.5+h,-h,0,.5+h,h)
    uv.push(0,0,1,0,1,1,0,1);indices.push(4,5,6,4,6,7)
  }
  const g=new T.BufferGeometry()
  g.setAttribute("position",new T.Float32BufferAttribute(positions,3))
  g.setAttribute("uv",new T.Float32BufferAttribute(uv,2))
  g.setIndex(indices);g.computeBoundingSphere()
  return g
}
function fallbackGeometry(T,type,far){
  const positions=[],normals=[],colors=[]
  const append=(g,x,y,z,color)=>{
    g.translate(x,y,z)
    const flat=g.index?g.toNonIndexed():g
    const p=flat.getAttribute("position"),n=flat.getAttribute("normal"),c=new T.Color(color)
    for(let i=0;i<p.count;i++){
      positions.push(p.getX(i),p.getY(i),p.getZ(i))
      normals.push(n.getX(i),n.getY(i),n.getZ(i))
      colors.push(c.r,c.g,c.b)
    }
    if(flat!==g)flat.dispose()
    g.dispose()
  }
  const pine=type==="pine",sides=far?4:7
  append(new T.CylinderGeometry(.006,.016,1,sides),0,.5,0,0x65503a)
  const tiers=far?2:5,base=pine?.36:.14,spread=pine?.14:.19
  for(let i=0;i<tiers;i++){
    const t=i/tiers,y=base+t*(1-base),height=Math.min((1-base)*.58,1-y)
    append(new T.ConeGeometry(spread*(1-t*.78),height,sides),0,y+height/2,0,
      i%2?0x355b37:0x3c6340)
  }
  append(new T.ConeGeometry(spread*.22,.2,sides),0,.9,0,0x355b37)
  const g=new T.BufferGeometry()
  for(const [key,array] of [["position",positions],["normal",normals],["color",colors]])
    g.setAttribute(key,new T.BufferAttribute(new Float32Array(array),3))
  g.computeBoundingSphere()
  return g
}
function disposeModel(root){
  const geometries=new Set(),materials=new Set(),textures=new Set()
  root?.traverse(o=>{
    if(o.geometry)geometries.add(o.geometry)
    for(const m of (Array.isArray(o.material)?o.material:[o.material])){
      if(!m)continue
      materials.add(m)
      for(const v of Object.values(m))if(v?.isTexture)textures.add(v)
    }
  })
  geometries.forEach(g=>g.dispose());materials.forEach(m=>m.dispose());textures.forEach(t=>t.dispose())
}

export function createEarthTreeRenderer(T,group,{lowPower=false,ground=-4.75,parseGltf=null}={}){
  const profile=treeLodProfile(lowPower)
  const status=treePackStatus(EARTH_TREE_MODELS)
  if(typeof document!=="undefined"&&types.some(type=>!Object.values(status[type]).every(Boolean)))
    console.warn("SpaceNova forest: incomplete tree LOD pack; run prepare_earth_tree_lods.py and rebuild",status)
  const fallbackMaterial=new T.MeshStandardMaterial({vertexColors:true,roughness:1})
  const batches=new Map(),models=new Map(),impostors=new Map(),cache=new Map()
  let disposed=false,last=null,dirty=true
  const transform=new T.Object3D()
  const makeBatch=(geometry,material,cap)=>{
    const mesh=new T.InstancedMesh(geometry,material,cap)
    mesh.count=0;mesh.frustumCulled=false;mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
    group.add(mesh);return mesh
  }
  for(const type of types)for(const tier of tiers){
    const geometry=fallbackGeometry(T,type,tier==="far")
    batches.set(type+":"+tier,makeBatch(geometry,fallbackMaterial,profile[tier+"Cap"]))
  }
  function installModel(type,tier,root){
    root.updateMatrixWorld(true)
    const box=new T.Box3().setFromObject(root)
    const size=box.getSize(new T.Vector3()),center=box.getCenter(new T.Vector3())
    if(!Number.isFinite(size.y)||size.y<=0||size.x/size.y>1.3||size.z/size.y>1.3)
      throw Error("Expected one upright tree specimen")
    const normalization=new T.Matrix4().makeScale(1/size.y,1/size.y,1/size.y)
      .multiply(new T.Matrix4().makeTranslation(-center.x,-box.min.y,-center.z))
    const parts=[]
    let triangles=0
    root.traverse(o=>{
      if(!o.isMesh)return
      if(o.isSkinnedMesh||o.isInstancedMesh||Array.isArray(o.material)||!o.geometry?.getAttribute("position"))
        throw Error("Expected static single-material tree meshes")
      triangles+=(o.geometry.index?.count??o.geometry.getAttribute("position").count)/3
      parts.push(o)
    })
    if(!parts.length||parts.length>8||triangles>(tier==="mid"?12000:15000))throw Error("Tree geometry budget exceeded")
    const meshes=[]
    const materials=new Map()
    try{
      // Validate every part before allocating the instanced geometry.
      // A rejected model falls back as a whole, never as white branches.
      for(const o of parts){
        if(materials.has(o.material))continue
        if(lowPower)materials.set(o.material,createMobileTreeMaterial(T,o.material))
        else{
          tuneFoliageMaterial(T,o.material)
          materials.set(o.material,o.material)
        }
      }
      for(const o of parts){
        const geometry=o.geometry.clone().applyMatrix4(normalization.clone().multiply(o.matrixWorld))
        try{meshes.push(makeBatch(geometry,materials.get(o.material),profile[tier+"Cap"]))}
        catch(error){geometry.dispose();throw error}
      }
    }catch(error){
      for(const mesh of meshes){group.remove(mesh);mesh.geometry.dispose();mesh.dispose()}
      if(lowPower)for(const material of materials.values())material.dispose()
      throw error
    }
    const replacements=lowPower?[...materials.values()]:[]
    models.set(type+":"+tier,{root,meshes,triangles,replacements});dirty=true
    if(lowPower)console.info("SpaceNova mobile tree",type,tier,triangles,
      replacements.map(m=>({name:m.name,width:m.map.image.width,height:m.map.image.height,alphaTest:m.alphaTest})))
  }
  if(typeof parseGltf==="function")for(const type of types)for(const tier of ["near","mid"]){
    const value=EARTH_TREE_MODELS?.[tier==="near"?"models":"middle"]?.[type]?.base64
    if(!status[type][tier])continue
    Promise.resolve().then(()=>parseGltf(Uint8Array.from(atob(value),c=>c.charCodeAt(0)).buffer))
      .then(gltf=>{
        if(disposed){disposeModel(gltf?.scene);return}
        try{installModel(type,tier,gltf.scene)}catch(error){
          disposeModel(gltf?.scene)
          console.warn("SpaceNova tree model rejected",type,tier,error)
        }
      }).catch(error=>console.warn("SpaceNova tree model failed to load",type,tier,error))
  }
  if(typeof document!=="undefined"&&T.TextureLoader)for(const type of types){
    const record=EARTH_TREE_MODELS?.impostors?.[type]
    if(!status[type].impostor)continue
    new T.TextureLoader().load("data:image/png;base64,"+record.base64,texture=>{
      if(disposed){texture.dispose();return}
      if(texture.image?.width!==512||texture.image?.height!==512){texture.dispose();return}
      texture.colorSpace=T.SRGBColorSpace
      const material=new T.MeshBasicMaterial({map:texture,alphaTest:.28,
        side:T.DoubleSide,transparent:false,toneMapped:false})
      const meshes={}
      try{
        // If a mesh tier fails, use a textured crossed-plane replacement,
        // not cones. Each tier still has its own bounded instance pool.
        for(const tier of tiers)
          meshes[tier]=makeBatch(impostorGeometry(T,tier!=="far"),material,profile[tier+"Cap"])
        impostors.set(type,{texture,material,meshes});dirty=true
      }catch{
        for(const mesh of Object.values(meshes)){group.remove(mesh);mesh.geometry.dispose();mesh.dispose()}
        material.dispose();texture.dispose()
      }
    },undefined,error=>console.warn("SpaceNova tree impostor failed to load",type,error))
  }
  function update(x,z,tiles,viewFar=Infinity){
    const tileKey=tiles.map(t=>t.i+":"+t.j).join(",")
    if(!dirty&&last?.tileKey===tileKey&&last.viewFar===viewFar&&Math.hypot(last.x-x,last.z-z)<12)return
    dirty=false;last={x,z,tileKey,viewFar}
    const active=new Set(tiles.map(t=>t.i+":"+t.j))
    for(const key of cache.keys())if(!active.has(key))cache.delete(key)
    for(const tile of tiles){
      const key=tile.i+":"+tile.j
      if(!cache.has(key))cache.set(key,geographicTrees(tile))
    }
    const trees=[...cache.values()].flat()
    const middleTriangles=Object.fromEntries(types.map(type=>[
      type,models.get(type+":mid")?.triangles??(impostors.has(type)?4:12000)
    ]))
    const plan=treeLodPlan(trees,x,z,lowPower,viewFar,middleTriangles)
    for(const mesh of batches.values())mesh.count=0
    for(const model of models.values())for(const mesh of model.meshes)mesh.count=0
    for(const imp of impostors.values())for(const mesh of Object.values(imp.meshes))mesh.count=0
    for(const [tier,list] of Object.entries(plan))for(const t of list){
      const key=t.type+":"+tier,model=models.get(key),imp=impostors.get(t.type)?.meshes[tier]
      const targets=model?.meshes??[imp??batches.get(key)]
      const yaw=imp&&tier==="far"?billboardYaw(t.x,t.z,x,z):t.yaw
      transform.position.set(t.x,ground+t.h,t.z);transform.rotation.set(0,yaw,0)
      transform.scale.set(t.size*t.width,t.size,t.size*t.width);transform.updateMatrix()
      for(const mesh of targets)mesh.setMatrixAt(mesh.count++,transform.matrix)
    }
    for(const mesh of [...batches.values(),...[...models.values()].flatMap(m=>m.meshes),
      ...[...impostors.values()].flatMap(m=>Object.values(m.meshes))])
      mesh.instanceMatrix.needsUpdate=true
  }
  return {update,dispose(){
    disposed=true;cache.clear()
    for(const mesh of batches.values()){group.remove(mesh);mesh.geometry.dispose();mesh.dispose()}
    fallbackMaterial.dispose()
    for(const {root,meshes,replacements} of models.values()){
      for(const mesh of meshes){group.remove(mesh);mesh.geometry.dispose();mesh.dispose()}
      // Replacement materials share the original maps, owned by root.
      for(const material of replacements)material.dispose()
      disposeModel(root)
    }
    models.clear()
    for(const {texture,material,meshes} of impostors.values()){
      for(const mesh of Object.values(meshes)){group.remove(mesh);mesh.geometry.dispose();mesh.dispose()}
      material.dispose();texture.dispose()
    }
    impostors.clear()
  }}
}
