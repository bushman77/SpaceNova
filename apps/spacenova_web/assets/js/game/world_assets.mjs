// First production content catalog. The launcher and game use the same
// pinned initial Earth revision. Future catalogs can enumerate more worlds.
export const REQUIRED_EARTH_ID="eqg:a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"
export function worldDigest(id){
  if(typeof id!=="string"||!/^eqg:[a-f0-9]{64}$/.test(id))throw Error("Invalid compiled world identity")
  return id.slice(4)
}
function nativeInvoke(invoke){
  if(typeof invoke!=="function")throw Error("World assets require the installed desktop client")
  return invoke
}
export async function checkRequiredWorld(invoke=globalThis.__TAURI__?.core?.invoke){
  return nativeInvoke(invoke)("world_asset_check",{digest:worldDigest(REQUIRED_EARTH_ID)})
}
// Pre-publication readiness gate. A locally imported legacy archive is not a
// published catalog. The next milestone will supply a real source and verify
// its required revisions before this gate can resolve. No network calls yet.
export async function checkPublishedWorld(){
  throw Error("Waiting for published game assets. No publishing source is configured yet.")
}
// The ordinary published-content gate remains unchanged. Only the native
// debug build can attest the explicit local-only playtest.
export async function checkGameContent(origin,invoke=globalThis.__TAURI__?.core?.invoke){
  try{
    await checkPublishedWorld()
    return "published"
  }catch(error){
    if(origin!=="http://127.0.0.1:4000"||typeof invoke!=="function")throw error
    await invoke("local_equipment_playtest_check",{origin})
    return "local_playtest"
  }
}
export async function readInstalledWorld(id,invoke=globalThis.__TAURI__?.core?.invoke){
  const raw=await nativeInvoke(invoke)("world_asset_read",{digest:worldDigest(id)})
  let bytes
  if(raw instanceof ArrayBuffer)bytes=new Uint8Array(raw)
  else if(raw instanceof Uint8Array)bytes=raw
  else if(Array.isArray(raw))bytes=Uint8Array.from(raw)
  else throw Error("Native world archive response is not binary")
  if(!bytes.length||bytes.length>256*1024*1024)throw Error("Invalid local world archive size")
  return bytes
}
export function worldAssetError(error){return error?.message||String(error)}
