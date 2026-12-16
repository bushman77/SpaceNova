// Mirror Core.World.ResourceCollision. Collision uses the server's
// deposit envelope, never mesh-derived bounds or hand pickup markers.
const PLAYER_RADIUS=.30,EPSILON=1e-9
export function resourceColliders(nodes){
  if(!Array.isArray(nodes))return []
  return nodes.slice(0,64).flatMap(n=>n?.shape==="deposit"&&n.method==="cut"&&
    typeof n.id==="string"&&Number.isSafeInteger(n.generation)&&n.generation>=0&&
    [n.x,n.z,n.collision_radius].every(Number.isFinite)&&
    Math.abs(n.x)<=8000&&Math.abs(n.z)<=8000&&n.collision_radius>0&&n.collision_radius<=2
    ? [{id:n.id,generation:n.generation,x:n.x,z:n.z,radius:n.collision_radius}]:[])
}
export function clearResourceStep(colliders,x,z,nx,nz){
  const dx=nx-x,dz=nz-z,lengthSquared=dx*dx+dz*dz
  return lengthSquared===0||colliders.every(({x:cx,z:cz,radius})=>{
    const rx=x-cx,rz=z-cz,startSquared=rx*rx+rz*rz
    const limit=(radius+PLAYER_RADIUS)**2,dot=rx*dx+rz*dz
    // On respawn inside the rock, only outward steps are allowed.
    if(startSquared<limit-EPSILON)
      return dot>=-EPSILON&&(rx+dx)**2+(rz+dz)**2>startSquared
    const t=Math.max(0,Math.min(1,-dot/lengthSquared))
    return (rx+t*dx)**2+(rz+t*dz)**2>=limit-EPSILON
  })
}
