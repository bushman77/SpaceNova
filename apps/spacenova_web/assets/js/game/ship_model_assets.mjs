import {disposeStationCharacter} from "./station_character_models.mjs"
import {receiptLocation, parseInstallReceipt, verifyInstalledAsset} from "./ship_asset_receipt.mjs"

// Visual-only allowlist. Install a preview with ai3d, then explicitly register
// its runtime_id here. No registration means no request and the original mesh.
// Registration alone does not display an asset: it must also match the identity
// ai3d recorded for it. See docs/SPACECRAFT_ASSET_VERIFICATION.md.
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

// One receipt describes every asset in its directory, and an entity node is
// created per ship, so the document is fetched once per directory per session.
// A rejected fetch is cached too: retrying it per spawned NPC would be a
// request storm for an asset that is not going to appear.
const RECEIPTS = new Map()

export function clearInstallReceiptCache() {
  RECEIPTS.clear()
}

function installReceipt(receiptPath, loadReceipt) {
  if (!RECEIPTS.has(receiptPath)) {
    RECEIPTS.set(receiptPath, Promise.resolve()
      .then(() => loadReceipt(receiptPath))
      .then(parseInstallReceipt)
      .catch(() => null))
  }
  return RECEIPTS.get(receiptPath)
}

async function fetchReceiptDocument(url) {
  // A missing receipt is a refusal, not a crash: no-store keeps a cached copy
  // from vouching for bytes that have since been reinstalled.
  const response = await fetch(url, {cache: "no-store"})
  if (!response.ok) return null
  return await response.json()
}

async function fetchAssetBytes(url) {
  const response = await fetch(url, {cache: "no-store"})
  if (!response.ok) throw Error(`${url} returned HTTP ${response.status}`)
  return await response.arrayBuffer()
}

// Called once when the existing entity node is created, never per frame.
// Preserve its identity, pose, ring and selection contract. A failed, stale or
// unverified load leaves the original node alone and releases any imported
// resources.
//
// The bytes are fetched, verified against the identity ai3d recorded for them,
// and only then parsed. Handing the URL to the loader instead would leave
// nothing to check, and parsing with an empty base path keeps a verified GLB
// from pulling unverified .bin or texture files behind the check: an installed
// spacecraft asset is a single self-contained file.
export async function installShipVisual(THREE, node, {
  loadBytes = fetchAssetBytes, parseGltf, loadReceipt = fetchReceiptDocument,
  isCurrent = () => true, resolveAsset = shipModelAsset, warn = console.warn,
} = {}) {
  const id = node?.userData?.modelId
  if (!Object.hasOwn(SHIP_MODEL_FITS, id)) return false
  const path = resolveAsset(id)
  if (!path || typeof loadBytes !== "function" || typeof parseGltf !== "function") return false
  const location = receiptLocation(path)
  if (!location) return false
  const originals = node.children.filter(child => child !== node.userData.ring)
  let gltf
  try {
    const [bytes, assets] = await Promise.all([
      loadBytes(path),
      installReceipt(location.receiptPath, loadReceipt),
    ])
    if (!isCurrent()) return false
    const verdict = await verifyInstalledAsset(assets, {modelId: id, filename: location.filename, bytes})
    if (!verdict.ok) {
      warn(`Keeping the procedural hull for ${id}: ${verdict.reason}`)
      return false
    }
    if (!verdict.validated) {
      warn(`Ship asset ${id} was installed without a runtime manifest; its validation and staleness were not confirmed.`)
    }
    if (!isCurrent()) return false
    gltf = await parseGltf(bytes)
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
  } catch (error) {
    disposeStationCharacter(gltf?.scene)
    warn(`Keeping the procedural hull for ${id}: ${error?.message || error}`)
    return false
  }
}
