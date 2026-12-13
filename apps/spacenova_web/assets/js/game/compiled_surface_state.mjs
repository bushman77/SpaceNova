// Shared identity gate for local compiled surface rendering. No legacy fallback.
const loaded=new Map()
export function compiledSurfaceId(pose){
  const id=pose?.terrain_data_id
  return pose?.room_id==="earth_surface"&&typeof id==="string"&&/^eqg:[0-9a-f]{64}$/.test(id)?id:null
}
export function compiledSurfaceReady(id){return (loaded.get(id)||0)>0}
export function retainCompiledSurface(id){
  loaded.set(id,(loaded.get(id)||0)+1)
  let released=false
  return ()=>{if(released)return;released=true;const count=(loaded.get(id)||1)-1;if(count)loaded.set(id,count);else loaded.delete(id)}
}
