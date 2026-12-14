import test from "node:test"
import assert from "node:assert/strict"
import {createHash} from "node:crypto"
import * as THREE from "three"
import {createSpaceNovaModel} from "./spacenova_model.mjs"
import {
  SHIP_MODEL_ASSETS, shipModelAsset, fitShipModel, installShipVisual, clearInstallReceiptCache,
} from "./ship_model_assets.mjs"

const close = (actual, expected) => assert.ok(Math.abs(actual - expected) < 1e-6, `${actual} != ${expected}`)
const preview = () => {
  const scene = new THREE.Group()
  // Deliberately wider than long, and offset from the origin.
  const hull = new THREE.Mesh(new THREE.BoxGeometry(10, 2, 14), new THREE.MeshBasicMaterial())
  hull.position.set(12, 3, -7)
  scene.add(hull)
  const nose = new THREE.Object3D()
  nose.position.set(17, 3, -7)
  scene.add(nose)
  return {scene, nose}
}

const ASSET = "/images/game/ship/spacenova.glb"
const GLB = new TextEncoder().encode("glTF-stand-in-payload").buffer
const sha256 = bytes => createHash("sha256").update(Buffer.from(bytes)).digest("hex")

const receipt = (overrides = {}) => ({
  schema: "ai3d.install_receipt.v1",
  assets: {
    "spacenova.glb": {
      runtime_id: "spacenova",
      design_id: "sn_hull_01",
      project_id: "spacenova",
      sha256: sha256(GLB),
      bytes: GLB.byteLength,
      manifest_revision: 4,
      manifest_glb_sha256: sha256(GLB),
      validated: true,
      ...overrides,
    },
  },
})

// The receipt is memoized per directory, so every test starts from a clean
// cache or it would inherit the previous test's verdict.
const install = (node, options = {}) => {
  clearInstallReceiptCache()
  return installShipVisual(THREE, node, {
    resolveAsset: () => ASSET,
    loadBytes: async () => GLB,
    loadReceipt: async () => receipt(),
    parseGltf: async () => preview(),
    warn: () => {},
    ...options,
  })
}

test("empty frozen registry retains procedural models without requesting assets", async () => {
  assert.ok(Object.isFrozen(SHIP_MODEL_ASSETS))
  for (const id of ["spacenova", "dart", "scow", "unknown", "__proto__", null]) {
    assert.equal(shipModelAsset(id), null)
  }
  const node = createSpaceNovaModel(THREE)
  const children = [...node.children]
  clearInstallReceiptCache()
  assert.equal(await installShipVisual(THREE, node, {
    loadBytes: () => assert.fail("must not request an unregistered model"),
    loadReceipt: () => assert.fail("must not read a receipt for an unregistered model"),
    parseGltf: () => assert.fail("must not parse an unregistered model"),
  }), false)
  assert.deepEqual(node.children, children)
})

test("fits off-centre wide spacecraft along declared bow axis, not widest dimension", () => {
  for (const [bowAxis, axis, sign] of [["+X", "x", 1], ["-Z", "z", -1]]) {
    const gltf = preview()
    const fitted = fitShipModel(THREE, gltf, {lengthMetres: 4.8, bowAxis})
    fitted.updateMatrixWorld(true)
    const box = new THREE.Box3().setFromObject(fitted)
    close(box.getSize(new THREE.Vector3())[axis], 4.8)
    close(box.getCenter(new THREE.Vector3()).length(), 0)
    close(gltf.nose.getWorldPosition(new THREE.Vector3())[axis], sign * 2.4)
    close(box.getSize(new THREE.Vector3()).y, 0.96)
  }
})

test("invalid geometry is rejected", () => {
  assert.throws(() => fitShipModel(THREE, {scene: new THREE.Group()}, {lengthMetres: 4.8, bowAxis: "+X"}))
  assert.throws(() => fitShipModel(THREE, preview(), {lengthMetres: 0, bowAxis: "+X"}))
})

test("verified replacement preserves entity transform, ID and target ring", async () => {
  const node = createSpaceNovaModel(THREE)
  const ring = node.userData.ring
  node.position.set(8, 9, 10)
  node.rotation.y = 0.5
  ring.visible = true
  let finish
  let reached
  const parsing = new Promise(resolve => {reached = resolve})
  const promise = install(node, {
    parseGltf: () => {
      reached()
      return new Promise(resolve => {finish = resolve})
    },
  })
  // Verification completes before parsing begins, and the procedural hull is
  // still standing at that point.
  await parsing
  assert.equal(node.children.length, 3)
  finish(preview())
  assert.equal(await promise, true)
  assert.equal(node.children.length, 2)
  assert.ok(node.children.includes(ring))
  assert.equal(ring.visible, true)
  assert.equal(node.userData.modelId, "spacenova")
  assert.deepEqual(node.position.toArray(), [8, 9, 10])
  close(node.rotation.y, 0.5)
})

test("missing, malformed and stale loads retain the procedural hull", async () => {
  for (const options of [
    {loadBytes: async () => {throw Error("missing")}},
    {parseGltf: async () => ({scene: new THREE.Group()})},
    {isCurrent: () => false},
  ]) {
    const node = createSpaceNovaModel(THREE)
    const children = [...node.children]
    assert.equal(await install(node, options), false)
    assert.deepEqual(node.children, children)
  }
})

test("an asset that does not match its recorded identity is refused and never parsed", async () => {
  const other = new TextEncoder().encode("a different build entirely").buffer
  const cases = [
    ["checksum mismatch", {loadBytes: async () => other, loadReceipt: async () => receipt({bytes: other.byteLength})}],
    ["byte length mismatch", {loadReceipt: async () => receipt({bytes: GLB.byteLength + 1})}],
    ["digest absent", {loadReceipt: async () => receipt({sha256: null})}],
    ["digest not hex", {loadReceipt: async () => receipt({sha256: "nope"})}],
    ["runtime ID mismatch", {loadReceipt: async () => receipt({runtime_id: "dart"})}],
    ["no receipt beside the asset", {loadReceipt: async () => null}],
    ["receipt unreadable", {loadReceipt: async () => {throw Error("HTTP 500")}}],
    ["unknown schema", {loadReceipt: async () => ({...receipt(), schema: "ai3d.install_receipt.v2"})}],
    ["no entry for this file", {loadReceipt: async () => ({schema: "ai3d.install_receipt.v1", assets: {}})}],
  ]
  for (const [label, options] of cases) {
    const node = createSpaceNovaModel(THREE)
    const children = [...node.children]
    const warnings = []
    assert.equal(await install(node, {
      ...options,
      parseGltf: () => assert.fail(`must not parse an unverified asset (${label})`),
      warn: message => warnings.push(message),
    }), false, label)
    assert.deepEqual(node.children, children, label)
    assert.equal(warnings.length >= 1, true, `${label} must say why the hull was kept`)
  }
})

test("an install without a runtime manifest renders but reports unconfirmed validation", async () => {
  const node = createSpaceNovaModel(THREE)
  const warnings = []
  assert.equal(await install(node, {
    loadReceipt: async () => receipt({validated: false, manifest_revision: null}),
    warn: message => warnings.push(message),
  }), true)
  assert.equal(node.children.length, 2)
  assert.match(warnings.join(" "), /runtime manifest/)
})

test("the receipt is read once for a directory, not once per spawned ship", async () => {
  clearInstallReceiptCache()
  let reads = 0
  for (let index = 0; index < 4; index += 1) {
    const node = createSpaceNovaModel(THREE)
    assert.equal(await installShipVisual(THREE, node, {
      resolveAsset: () => ASSET,
      loadBytes: async () => GLB,
      loadReceipt: async () => {reads += 1; return receipt()},
      parseGltf: async () => preview(),
      warn: () => {},
    }), true)
  }
  assert.equal(reads, 1)
})

test("an entity that disappears mid-verification is never given a hull", async () => {
  const node = createSpaceNovaModel(THREE)
  const children = [...node.children]
  let present = true
  assert.equal(await install(node, {
    loadBytes: async () => {present = false; return GLB},
    isCurrent: () => present,
    parseGltf: () => assert.fail("must not parse for a departed entity"),
  }), false)
  assert.deepEqual(node.children, children)
})
