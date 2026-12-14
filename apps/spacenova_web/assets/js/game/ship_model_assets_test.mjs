import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {createSpaceNovaModel} from "./spacenova_model.mjs"
import {SHIP_MODEL_ASSETS, shipModelAsset, fitShipModel, installShipVisual} from "./ship_model_assets.mjs"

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

test("empty frozen registry retains procedural models without requesting assets", async () => {
  assert.ok(Object.isFrozen(SHIP_MODEL_ASSETS))
  for (const id of ["spacenova", "dart", "scow", "unknown", "__proto__", null]) {
    assert.equal(shipModelAsset(id), null)
  }
  const node = createSpaceNovaModel(THREE)
  const children = [...node.children]
  assert.equal(await installShipVisual(THREE, node, {
    loadGltf: () => assert.fail("must not request an unregistered model"),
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

test("successful replacement preserves entity transform, ID and target ring", async () => {
  const node = createSpaceNovaModel(THREE)
  const ring = node.userData.ring
  node.position.set(8, 9, 10)
  node.rotation.y = 0.5
  ring.visible = true
  let finish
  const promise = installShipVisual(THREE, node, {
    resolveAsset: () => "/images/game/ship/spacenova.glb",
    loadGltf: () => new Promise(resolve => {finish = resolve}),
  })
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
  for (const [loadGltf, isCurrent] of [
    [async () => {throw Error("missing")}, () => true],
    [async () => ({scene: new THREE.Group()}), () => true],
    [async () => preview(), () => false],
  ]) {
    const node = createSpaceNovaModel(THREE)
    const children = [...node.children]
    assert.equal(await installShipVisual(THREE, node, {
      loadGltf, isCurrent, resolveAsset: () => "/images/game/ship/spacenova.glb",
    }), false)
    assert.deepEqual(node.children, children)
  }
})
