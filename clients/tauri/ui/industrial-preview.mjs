import * as THREE from "./game/vendor/three.module.js"
import {GLTFLoader} from "./game/vendor/loaders/GLTFLoader.js"
import {loadClaimPreview,disposeClaim} from "./game/industrial_claim_asset.mjs"

async function localFile(name){
  const response=await fetch(new URL("./industrial-preview/"+name,document.baseURI),{cache:"no-store"})
  if(!response.ok)throw Error("Local Territorial Claim not staged. Install the AI3D preview and build with SPACENOVA_INDUSTRIAL_PREVIEW=1.")
  return response
}
export async function mountClaimPreview(canvas,isCurrent){
  const {scene:model,manifest}=await loadClaimPreview({
    THREE,
    loadDocument:async()=>(await localFile("territorial-claim.json")).json(),
    loadBytes:async()=>(await localFile("territorial-claim.glb")).arrayBuffer(),
    parseGltf:bytes=>new GLTFLoader().parseAsync(bytes,"")
  })
  if(!isCurrent()){disposeClaim(model);return ()=>{}}
  let renderer
  const scene=new THREE.Scene()
  try{
    scene.background=new THREE.Color("#182a35")
    scene.add(model)
    const [w,h,l]=manifest.collision_size_m, size=Math.max(w,h,l,1)
    const camera=new THREE.PerspectiveCamera(43,1,.01,size*100)
    const light=new THREE.DirectionalLight(0xfff5df,3);light.position.set(3,5,4)
    scene.add(light,new THREE.HemisphereLight(0xc5ddff,0x635c42,2))
    const grid=new THREE.GridHelper(Math.max(6,size*5),20,0x617985,0x344854);scene.add(grid)
    const anchor=new THREE.Mesh(new THREE.RingGeometry(manifest.interaction_radius_m*.97,manifest.interaction_radius_m,40),new THREE.MeshBasicMaterial({color:0x4ce2ab,side:THREE.DoubleSide}))
    anchor.rotation.x=-Math.PI/2;anchor.position.set(manifest.interaction_m[0],.01,manifest.interaction_m[2]);scene.add(anchor)
    renderer=new THREE.WebGLRenderer({canvas,antialias:true})
    const resize=()=>{const {width,height}=canvas.getBoundingClientRect();renderer.setPixelRatio(Math.min(devicePixelRatio||1,2));renderer.setSize(Math.max(width,1),Math.max(height,1),false);camera.aspect=Math.max(width,1)/Math.max(height,1);camera.updateProjectionMatrix()}
    const observer=new ResizeObserver(resize);observer.observe(canvas);resize()
    renderer.setAnimationLoop(t=>{
      const a=t*.00025+.6;camera.position.set(Math.sin(a)*size*2.6,size*1.65,Math.cos(a)*size*2.6);camera.lookAt(0,h*.47,0);renderer.render(scene,camera)
    })
    return ()=>{observer.disconnect();renderer.setAnimationLoop(null);disposeClaim(scene);renderer.dispose()}
  }catch(error){disposeClaim(scene);renderer?.dispose();throw error}
}
