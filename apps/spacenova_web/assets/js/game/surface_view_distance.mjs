// Local visual preference only: never widens authoritative terrain coverage.
export const SURFACE_VIEW_KEY = "spacenova.surface-view-distance.v1"
export const SURFACE_VIEW_OPTIONS = Object.freeze([
  Object.freeze({id:"short", label:"1.5 km — Short", ring:3, fogNear:950, fogFar:1450, far:1500}),
  Object.freeze({id:"medium", label:"2.5 km — Medium", ring:5, fogNear:1650, fogFar:2450, far:2500}),
  Object.freeze({id:"long", label:"4 km — Long", ring:8, fogNear:2700, fogFar:3950, far:4000}),
])
export const SPACE_FAR = 3000

export function surfaceViewSpec(value, lowPower=false) {
  if (lowPower) return SURFACE_VIEW_OPTIONS[0]
  return SURFACE_VIEW_OPTIONS.find(option=>option.id===value) || SURFACE_VIEW_OPTIONS[1]
}

export function readSurfaceView(storage) {
  try {return surfaceViewSpec(storage?.getItem(SURFACE_VIEW_KEY)).id}
  catch {return "medium"}
}

export function saveSurfaceView(storage, value) {
  const id=surfaceViewSpec(value).id
  try {storage?.setItem(SURFACE_VIEW_KEY,id)} catch {}
  return id
}

export function applyViewFar(camera, spec=null) {
  const far=spec?.far ?? SPACE_FAR
  if(camera.far!==far){
    camera.far=far
    camera.updateProjectionMatrix()
  }
}
