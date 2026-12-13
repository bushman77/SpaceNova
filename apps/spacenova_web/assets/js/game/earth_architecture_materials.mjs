// Architectural PBR surfaces for the Earth arrival site.
//
// Appearance only. One texture set is loaded once per scene and shared by
// every mesh that uses a surface; tiling comes from world-scaled geometry UVs
// rather than per-mesh texture copies, so repeating a material across the pad,
// a walkway and an apron costs no additional GPU memory. A missing, partial or
// corrupt pack is not an error: each surface independently falls back to the
// flat colour the site shipped with, and all geometry still renders.
import {EARTH_ARCHITECTURE_DATA} from "./earth_architecture_data.mjs"

export const ARCHITECTURE_TEXTURE_CREDIT = "Architectural materials: Poly Haven (CC0)"

// Metres of world space per texture repeat. These are architectural scales:
// a paving tile reads as a slab, not as a pattern stretched over a building.
export const SURFACE_TILE_M = Object.freeze({
  concrete: 4,
  asphalt: 6,
  corrugated_iron: 2.5,
})

// Flat fallbacks match the colours the arrival site used before this pass.
export const SURFACE_FALLBACK = Object.freeze({
  concrete: {color: 0x707b7d, roughness: .95, metalness: 0},
  asphalt: {color: 0x3b3f42, roughness: .88, metalness: 0},
  corrugated_iron: {color: 0x8b8c80, roughness: .62, metalness: .65},
})

const COLOR_ROLES = new Set(["albedo"])
const OPTIONAL_ROLES = ["normal", "roughness", "ao", "metalness"]
const SUPPORTED_RESOLUTIONS = new Set(["512", "1k", "2k"])
const MAX_URI_BYTES = 6 * 1024 * 1024

function mapUri(value) {
  return typeof value === "string" &&
    /^data:image\/(jpeg|png);base64,[A-Za-z0-9+/=]+$/.test(value) &&
    value.length <= MAX_URI_BYTES
}

/**
 * Validate a generated pack and flatten it into a load plan.
 *
 * A surface contributes only if its base colour map is present and every map
 * it declares is well formed. Malformed surfaces are dropped individually so
 * one bad entry cannot cost the whole pack.
 */
export function architectureTexturePlan(data, lowPower = false) {
  if (!data || typeof data !== "object") return []
  if (!SUPPORTED_RESOLUTIONS.has(data.resolution)) return []
  const surfaces = data.surfaces
  if (!surfaces || typeof surfaces !== "object") return []
  const plan = []
  for (const name of Object.keys(SURFACE_TILE_M)) {
    const maps = surfaces[name]
    if (!maps || typeof maps !== "object") continue
    if (!mapUri(maps.albedo?.uri)) continue
    const roles = ["albedo"]
    if (!lowPower) {
      for (const role of OPTIONAL_ROLES) {
        if (maps[role] === undefined) continue
        roles.push(role)
      }
    }
    if (!roles.every(role => mapUri(maps[role]?.uri))) continue
    for (const role of roles) plan.push({surface: name, role, uri: maps[role].uri})
  }
  return plan
}

// A self-contained GLB embedded in the pack. Kept separate from the surface
// maps because a model is parsed, not decoded as a texture.
const MAX_MODEL_BASE64 = 8 * 1024 * 1024

/**
 * Validate and return an embedded model entry, or null if the pack has none.
 *
 * A missing or malformed model is never an error: the caller is expected to
 * fall back to simple geometry so the scene still reads correctly.
 */
export function architectureModel(name, data = EARTH_ARCHITECTURE_DATA) {
  const entry = data?.models?.[name]
  if (!entry || typeof entry.base64 !== "string") return null
  if (!/^[A-Za-z0-9+/=]+$/.test(entry.base64) || entry.base64.length > MAX_MODEL_BASE64) return null
  if (!Number.isFinite(entry.triangles) || entry.triangles <= 0) return null
  return entry
}

/**
 * Rescale a box geometry's UVs so the texture tiles at a fixed world size.
 *
 * Three.js lays box faces out as +x, -x, +y, -y, +z, -z, each spanning 0..1.
 * Multiplying each face by its own world extent keeps the tile square on
 * every face and lets one shared texture serve meshes of any dimension.
 */
export function scaleBoxUvs(uv, width_m, height_m, depth_m, tile_m) {
  if (!uv || uv.length % 12 !== 0 || uv.length < 12) throw new Error("Expected box UV pairs")
  if (!(tile_m > 0) || ![width_m, height_m, depth_m].every(v => v > 0)) {
    throw new Error("Box dimensions and tile size must be positive")
  }
  const perFace = uv.length / 6
  const scales = [
    [depth_m, height_m], [depth_m, height_m],
    [width_m, depth_m], [width_m, depth_m],
    [width_m, height_m], [width_m, height_m],
  ]
  for (let face = 0; face < 6; face++) {
    const [su, sv] = scales[face]
    for (let i = 0; i < perFace; i += 2) {
      const k = face * perFace + i
      uv[k] *= su / tile_m
      uv[k + 1] *= sv / tile_m
    }
  }
  return uv
}

/**
 * Install the shared architectural surfaces.
 *
 * Returns immediately with usable materials. Textures are attached later if
 * the pack loads; a scene change disposes every texture this call created,
 * including loads still in flight, so repeated entry and exit does not leak.
 */
export function installArchitectureMaterials(T, {
  lowPower = false,
  data = EARTH_ARCHITECTURE_DATA,
} = {}) {
  const materials = new Map()
  const textures = new Set()
  let disposed = false

  const material = name => {
    if (!Object.hasOwn(SURFACE_FALLBACK, name)) return null
    if (!materials.has(name)) {
      const fallback = SURFACE_FALLBACK[name]
      materials.set(name, new T.MeshStandardMaterial({
        color: fallback.color,
        roughness: fallback.roughness,
        metalness: lowPower ? 0 : fallback.metalness,
      }))
    }
    return materials.get(name)
  }

  const dispose = () => {
    disposed = true
    for (const texture of textures) texture.dispose()
    textures.clear()
    for (const entry of materials.values()) entry.dispose()
    materials.clear()
  }

  const plan = architectureTexturePlan(data, lowPower)
  if (!plan.length || typeof T.TextureLoader !== "function" || typeof document === "undefined") {
    return {material, dispose, ready: Promise.resolve(false), tileSize: SURFACE_TILE_M}
  }

  const loader = new T.TextureLoader()
  const loaded = new Map()
  const ready = Promise.allSettled(plan.map(({surface, role, uri}) => new Promise((resolve, reject) => {
    loader.load(uri, texture => {
      if (disposed) {
        texture.dispose()
        resolve(null)
        return
      }
      textures.add(texture)
      texture.wrapS = texture.wrapT = T.RepeatWrapping
      texture.colorSpace = COLOR_ROLES.has(role) ? T.SRGBColorSpace : T.NoColorSpace
      texture.anisotropy = lowPower ? 2 : 8
      texture.needsUpdate = true
      if (!loaded.has(surface)) loaded.set(surface, {})
      loaded.get(surface)[role] = texture
      resolve({surface, role})
    }, undefined, reject)
  }))).then(() => {
    if (disposed) return false
    let applied = false
    for (const [surface, maps] of loaded) {
      // A surface is only promoted once its own base colour arrived; a partly
      // failed surface keeps the flat fallback rather than rendering untextured
      // normals over a missing albedo.
      if (!maps.albedo) continue
      const entry = material(surface)
      if (!entry) continue
      entry.map = maps.albedo
      // The fallback swatch is not a tint for an authored base-colour map.
      entry.color.setHex(0xffffff)
      if (maps.normal) entry.normalMap = maps.normal
      if (maps.roughness) {
        entry.roughnessMap = maps.roughness
        entry.roughness = 1
      }
      if (maps.ao) entry.aoMap = maps.ao
      if (maps.metalness) {
        entry.metalnessMap = maps.metalness
        entry.metalness = 1
      }
      entry.needsUpdate = true
      applied = true
    }
    return applied
  })
  return {material, dispose, ready, tileSize: SURFACE_TILE_M}
}
