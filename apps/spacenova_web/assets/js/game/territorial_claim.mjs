import * as THREE from "three"

export const CLAIM_HALF=5
export const TERRITORY_HALF=256
export const PROTECTED={min_x:-75,max_x:75,min_z:-75,max_z:75}
export const claimBounds=(x,z)=>({min_x:x-CLAIM_HALF,max_x:x+CLAIM_HALF,min_z:z-CLAIM_HALF,max_z:z+CLAIM_HALF})
export const overlaps=(a,b)=>a.min_x<=b.max_x&&a.max_x>=b.min_x&&a.min_z<=b.max_z&&a.max_z>=b.min_z
export const contains=(a,b)=>a.min_x<=b.min_x&&a.max_x>=b.max_x&&a.min_z<=b.min_z&&a.max_z>=b.max_z
export function validPlot(b){
  return b&&[b.min_x,b.max_x,b.min_z,b.max_z].every(Number.isFinite)&&
    b.min_x>=-TERRITORY_HALF&&b.max_x<=TERRITORY_HALF&&b.min_z>=-TERRITORY_HALF&&b.max_z<=TERRITORY_HALF&&
    Math.abs(b.max_x-b.min_x-10)<1e-6&&Math.abs(b.max_z-b.min_z-10)<1e-6
}
export function claimable(b,world){
  return validPlot(b)&&!world.territories?.some(t=>t.owned)&&
    ![PROTECTED,...(world.territories||[]).map(t=>t.territory),...(world.placementBounds||[])].some(a=>overlaps(a,b))&&
    [0,5,10].every(i=>[0,5,10].every(j=>Number.isFinite(world.ground(b.min_x+i,b.min_z+j))))
}
export function withinOwnedClaim(b,world){
  return !!world.territories?.some(t=>t.owned&&contains(t.territory,b))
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
// the entire 10 m parcel visible, independent of console rotation.
export function claimHologram(){
  const geo=new THREE.BoxGeometry(10,3,10)
  const outline=new THREE.LineSegments(new THREE.EdgesGeometry(geo),
    new THREE.LineBasicMaterial({color:0x41de99,transparent:true,opacity:.85,depthWrite:false}))
  geo.dispose()
  outline.position.y=1.5
  return outline
}
