// Local terrain contract. Keep in parity with Core.World.EarthTerrain.
import {compiledSurfaceId,compiledSurfaceReady} from "./compiled_surface_state.mjs"
import {DEM_BASE64, DEM_SHA256, DEM_DATUM_M, DEM_ATTRIBUTION} from "./earth_dem_data.mjs"
export {DEM_DATUM_M, DEM_ATTRIBUTION}
export const TERRAIN_DATA_ID = DEM_SHA256 || "procedural-v2"
const DEM_SIDE = 323, DEM_HALF = 8050, DEM_STEP = 50
const bytes = DEM_BASE64 === null ? null : Uint8Array.from(atob(DEM_BASE64), c => c.charCodeAt(0))
if (bytes && bytes.byteLength !== DEM_SIDE*DEM_SIDE*2) throw Error("Invalid Earth DEM grid")
const dem = bytes ? new DataView(bytes.buffer) : null
export function sampleDem(view, x, z) {
  const gx = Math.max(0,Math.min(DEM_SIDE-1,(x+DEM_HALF)/DEM_STEP))
  const gz = Math.max(0,Math.min(DEM_SIDE-1,(z+DEM_HALF)/DEM_STEP))
  const i = Math.min(DEM_SIDE-2,Math.floor(gx)), j = Math.min(DEM_SIDE-2,Math.floor(gz))
  const u = gx-i, v = gz-j
  const value = (i,j) => view.getInt16((j*DEM_SIDE+i)*2,true)/10
  const a=value(i,j), b=value(i+1,j), c=value(i,j+1), d=value(i+1,j+1)
  return u+v<=1 ? a+u*(b-a)+v*(c-a) : d+(1-u)*(c-d)+(1-v)*(b-d)
}
export function terrainCompatible(pose) {
  const compiled=compiledSurfaceId(pose)
  if(compiled)return compiledSurfaceReady(compiled)
  return pose?.room_id !== "earth_surface" ||
    (pose.terrain_data_id || "procedural-v2") === TERRAIN_DATA_ID
}
// Playable local coverage is separate from the DEM sampling halo.
export const TERRAIN_COVERAGE_HALF_M = 8000
export function terrainCovered(x,z) {
  return Number.isFinite(x) && Number.isFinite(z) &&
    Math.abs(x) <= TERRAIN_COVERAGE_HALF_M && Math.abs(z) <= TERRAIN_COVERAGE_HALF_M
}
export function terrainSample(x,z) {
  return terrainCovered(x,z) ? terrainHeight(x,z) : null
}
export const GRID_STEP = 10
export function terrainVertex(x,z) {
  if (!dem) return proceduralVertex(x,z)
  const t = Math.max(0,Math.min(1,(Math.max(Math.abs(x),Math.abs(z))-70)/530))
  return t === 0 ? 0 : sampleDem(dem,x,z)*t*t*(3-2*t)
}
export function proceduralVertex(x, z) {
  const t = Math.max(0, Math.min(1, (Math.max(Math.abs(x), Math.abs(z)) - 70) / 330))
  const blend = t*t*(3-2*t)
  const broad = 45 + 35*Math.sin(x/310)*Math.cos(z/380)
  const detail = 8*Math.sin((x+z)/63)+5*Math.cos((x-z)/39)
  const ridge = 220*Math.exp(-Math.pow((z+930+180*Math.sin(x/480))/260,2))
  const hill = 95*Math.exp(-(Math.pow((x-520)/280,2)+Math.pow((z-340)/410,2)))
  return blend*(broad+detail+ridge+hill)
}
export function terrainHeight(x,z,sample=terrainVertex) {
  const x0 = Math.floor(x/GRID_STEP)*GRID_STEP, z0 = Math.floor(z/GRID_STEP)*GRID_STEP
  const u = (x-x0)/GRID_STEP, v = (z-z0)/GRID_STEP
  const a = sample(x0,z0), b = sample(x0+GRID_STEP,z0)
  const c = sample(x0,z0+GRID_STEP), d = sample(x0+GRID_STEP,z0+GRID_STEP)
  return u+v <= 1 ? a+u*(b-a)+v*(c-a) : d+(1-u)*(c-d)+(1-v)*(b-d)
}
// Preserve the original interior model's vertical datum and eye height.
export const terrainOffset = (x,z) => terrainHeight(x,z)
