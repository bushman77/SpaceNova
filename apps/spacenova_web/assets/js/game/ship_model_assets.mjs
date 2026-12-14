import {disposeStationCharacter} from "./station_character_models.mjs"

// Visual-only allowlist. Install a preview with ai3d, then explicitly register
// its runtime_id here. No registration means no request and the original mesh.
export const SHIP_MODEL_ASSETS = Object.freeze({
  // spacenova: "/images/game/ship/spacenova.glb",
})

// Existing game-local lengths, not the physical lengths in a design document.
// The player model is +X bow; the two NPC models use -Z bow. All use +Y up.
const SHIP_MODEL_FITS = Object.freeze({
  spacenova: Object.freeze({lengthMetres: 4.8, bowAxis: "+X"}),
  dart: Object.freeze({lengthMetres: 3.9, bowAxis: "-Z"}),
  scow: Object.freeze({lengthMetres: 7.04, bowAxis: "-Z"}),
})

export function shipModelAsset(modelId) {
  if (typeof modelId !== "string" ||
      !Object.hasOwn(SHIP_MODEL_FITS, modelId) ||
      !Object.hasOwn(SHIP_MODEL_ASSETS, modelId)) return null
  const path = SHIP_MODEL_ASSETS[modelId]
  return path === "/images/game/ship/" + modelId + ".glb" ? path : null
}

// The native AI3D spacecraft generator explicitly exports +X bow, +Y dorsal.
// Bounds alone cannot distinguish the bow from the stern (or a wide wing
// from a long hull). Use that verified export convention, not longest-axis
// inference; sourceBowAxis can be explicitly set for a differently authored GLB.
const YAW = Object.freeze({"+X": 0, "-Z": Math.PI / 2, "-X": Math.PI, "+Z": -Math.PI / 2})

export function fitShipModel(THREE, gltf, {
  lengthMetres, bowAxis, sourceBowAxis = "+X",
} = {}) {
  if (!gltf?.scene || !(Number.isFinite(lengthMetres) && lengthMetres > 0) ||
      !Object.hasOwn(YAW, bowAxis) || !Object.hasOwn(YAW, sourceBowAxis)) {
    throw new Error("Invalid ship GLB or axis specification")
  }
  const oriented = new THREE.Group()
  oriented.rotation.y = YAW[bowAxis] - YAW[sourceBowAxis]
  oriented.add(gltf.scene)
  oriented.updateMatrixWorld(true)
  const bounds = new THREE.Box3().setFromObject(oriented)
  const size = bounds.getSize(new THREE.Vector3())
  const center = bounds.getCenter(new THREE.Vector3())
  const axis = bowAxis.endsWith("X") ? "x" : "z"
  if (bounds.isEmpty() || ![size.x, size.y, size.z, center.x, center.y, center.z].every(Number.isFinite) ||
      !(size[axis] > 0)) {
    throw new Error("Empty or invalid ship GLB bounds")
  }
  const scale = lengthMetres / size[axis]
  if (!Number.isFinite(scale) || scale <= 0) throw new Error("Invalid ship GLB scale")
  const fitted = new THREE.Group()
  fitted.name = "imported-ship"
  fitted.scale.setScalar(scale)
  oriented.position.copy(center).negate()
  fitted.add(oriented)
  return fitted
}

// Called once when the existing entity node is created, never per frame.
// Preserve its identity, pose, ring and selection contract. A failed or stale
// load leaves the original node alone and releases any imported resources.
export async function installShipVisual(THREE, node, {
  loadGltf, isCurrent = () => true, resolveAsset = shipModelAsset,
} = {}) {
  const id = node?.userData?.modelId
  if (!Object.hasOwn(SHIP_MODEL_FITS, id)) return false
  const path = resolveAsset(id)
  if (!path || typeof loadGltf !== "function") return false
  const originals = node.children.filter(child => child !== node.userData.ring)
  let gltf
  try {
    gltf = await loadGltf(path)
    if (!isCurrent()) {
      disposeStationCharacter(gltf?.scene)
      return false
    }
    const fitted = fitShipModel(THREE, gltf, SHIP_MODEL_FITS[id])
    node.add(fitted)
    for (const child of originals) {
      node.remove(child)
      disposeStationCharacter(child)
    }
    return true
  } catch {
    disposeStationCharacter(gltf?.scene)
    return false
  }
}
