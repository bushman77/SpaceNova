// Shared local asset contract; no claim authority or world placement.
export const CLAIM_MODEL="territorial-claim"
export const MAX_BYTES=2407112
const validVector=v=>Array.isArray(v)&&v.length===3&&v.every(Number.isFinite)
export function verifyClaimMetadata(m,bytes){
  if(m?.schema!=="ai3d.industrial_preview.v1"||m.runtime_id!==CLAIM_MODEL||
    m.facility_kind!=="territorial_claim"||m.commissioned!==false||
    m.coordinate_convention!=="metres; Y up; ground origin; front +Z"||
    !validVector(m.collision_size_m)||!m.collision_size_m.every(v=>v>=.5&&v<=30)||
    !validVector(m.collision_center_m)||!validVector(m.interaction_m)||
    !Number.isFinite(m.interaction_radius_m)||m.interaction_radius_m<.25||m.interaction_radius_m>5||
    !/^[a-f0-9]{64}$/.test(m.glb_sha256||"")||!Number.isInteger(m.glb_bytes)||
    m.glb_bytes!==bytes.byteLength||bytes.byteLength<20||bytes.byteLength>MAX_BYTES)
    throw Error("Invalid Territorial Claim preview metadata")
  const [w,h,l]=m.collision_size_m,[x,y,z]=m.interaction_m
  if(m.collision_center_m.some((v,i)=>v!==[0,h/2,0][i])||Math.abs(x)>w/2||y<0||y>h||z<l/2+.1||z>l/2+5)
    throw Error("Invalid Territorial Claim collider or anchor")
  const v=new DataView(bytes)
  if(v.getUint32(0,true)!==0x46546c67||v.getUint32(4,true)!==2||v.getUint32(8,true)!==bytes.byteLength||
    v.getUint32(16,true)!==0x4e4f534a)throw Error("Invalid GLB header")
  const n=v.getUint32(12,true)
  if(n===0||n%4||n>bytes.byteLength-20)throw Error("Invalid GLB JSON length")
  const doc=JSON.parse(new TextDecoder().decode(new Uint8Array(bytes,20,n)))
  if(doc.asset?.version!=="2.0"||!Array.isArray(doc.meshes)||!doc.meshes.length||
    ["buffers","images"].some(k=>(doc[k]||[]).some(row=>Object.hasOwn(row,"uri"))))
    throw Error("Expected self-contained GLB model")
  return m
}
export async function loadClaimPreview({loadDocument,loadBytes,parseGltf,THREE}){
  const [manifest,bytes]=await Promise.all([loadDocument(),loadBytes()])
  verifyClaimMetadata(manifest,bytes)
  if(!globalThis.crypto?.subtle)throw Error("SHA-256 unavailable")
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),v=>v.toString(16).padStart(2,"0")).join("")
  if(hash!==manifest.glb_sha256)throw Error("Territorial Claim GLB digest mismatch")
  const gltf=await parseGltf(bytes)
  try{
    if(!gltf?.scene)throw Error("Missing GLB scene")
    const b=new THREE.Box3().setFromObject(gltf.scene),[w,h,l]=manifest.collision_size_m,e=.001
    if(b.isEmpty()||![b.min.x,b.min.y,b.min.z,b.max.x,b.max.y,b.max.z].every(Number.isFinite)||
      b.min.x < -w/2-e||b.max.x>w/2+e||b.min.y < -e||b.max.y>h+e||b.min.z < -l/2-e||b.max.z>l/2+e)
      throw Error("Claim model exceeds declared collision envelope")
    return {scene:gltf.scene,manifest}
  }catch(error){disposeClaim(gltf?.scene);throw error}
}
export function disposeClaim(root){
  const resources=new Set()
  root?.traverse(node=>{
    if(node.geometry)resources.add(node.geometry)
    for(const m of Array.isArray(node.material)?node.material:[node.material]){
      if(!m)continue
      resources.add(m)
      for(const v of Object.values(m))if(v?.isTexture)resources.add(v)
    }
  })
  for(const r of resources)r.dispose()
}
