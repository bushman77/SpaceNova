import test from "node:test"
import assert from "node:assert/strict"
import {createHash} from "node:crypto"
import {
  RECEIPT_SCHEMA, RECEIPT_FILENAME, receiptLocation, parseInstallReceipt, digestHex,
  verifyInstalledAsset,
} from "./ship_asset_receipt.mjs"

const GLB = new TextEncoder().encode("glTF-stand-in-payload").buffer
const EXPECTED = createHash("sha256").update(Buffer.from(GLB)).digest("hex")

const entry = (overrides = {}) => ({
  runtime_id: "spacenova",
  design_id: "sn_hull_01",
  project_id: "spacenova",
  sha256: EXPECTED,
  bytes: GLB.byteLength,
  manifest_revision: 4,
  manifest_glb_sha256: EXPECTED,
  validated: true,
  ...overrides,
})

const verify = (assets, overrides = {}) => verifyInstalledAsset(assets, {
  modelId: "spacenova", filename: "spacenova.glb", bytes: GLB, ...overrides,
})

test("the receipt is located beside the asset, whatever the asset directory is", () => {
  assert.deepEqual(receiptLocation("/images/game/ship/spacenova.glb"), {
    filename: "spacenova.glb",
    receiptPath: "/images/game/ship/" + RECEIPT_FILENAME,
  })
  assert.deepEqual(receiptLocation("/a/b/c/dart.glb"), {
    filename: "dart.glb",
    receiptPath: "/a/b/c/" + RECEIPT_FILENAME,
  })
  for (const path of [null, 42, "", "spacenova.glb", "/images/game/ship/"]) {
    assert.equal(receiptLocation(path), null, String(path))
  }
})

test("only the recorded schema is read, and an unreadable document is not a verdict", () => {
  assert.deepEqual(parseInstallReceipt({schema: RECEIPT_SCHEMA, assets: {"a.glb": entry()}}), {"a.glb": entry()})
  assert.deepEqual(parseInstallReceipt({schema: RECEIPT_SCHEMA, assets: {}}), {})
  for (const document of [
    null, undefined, 7, "text", [],
    {},
    {schema: "ai3d.install_receipt.v2", assets: {}},
    {schema: RECEIPT_SCHEMA},
    {schema: RECEIPT_SCHEMA, assets: null},
    {schema: RECEIPT_SCHEMA, assets: []},
    {schema: RECEIPT_SCHEMA, assets: "none"},
  ]) {
    assert.equal(parseInstallReceipt(document), null, JSON.stringify(document))
  }
})

test("digest matches the install side's SHA-256 of the same bytes", async () => {
  assert.equal(await digestHex(GLB), EXPECTED)
  assert.match(await digestHex(new ArrayBuffer(0)), /^[0-9a-f]{64}$/)
})

test("matching bytes verify, and report whether a manifest was enforced", async () => {
  const matched = await verify({"spacenova.glb": entry()})
  assert.deepEqual(matched, {ok: true, validated: true, revision: 4})
  const unvalidated = await verify({"spacenova.glb": entry({validated: false, manifest_revision: null})})
  assert.deepEqual(unvalidated, {ok: true, validated: false, revision: null})
})

test("every way an asset can fail to be the one that was recorded is refused", async () => {
  const other = new TextEncoder().encode("a different build entirely").buffer
  const cases = [
    ["no receipt", null, {}],
    ["receipt not an object", "text", {}],
    ["no entry for the file", {"dart.glb": entry()}, {}],
    ["entry is null", {"spacenova.glb": null}, {}],
    ["entry is an array", {"spacenova.glb": [entry()]}, {}],
    ["runtime ID mismatch", {"spacenova.glb": entry({runtime_id: "dart"})}, {}],
    ["runtime ID absent", {"spacenova.glb": entry({runtime_id: undefined})}, {}],
    ["byte length mismatch", {"spacenova.glb": entry({bytes: GLB.byteLength + 1})}, {}],
    ["byte length absent", {"spacenova.glb": entry({bytes: null})}, {}],
    ["digest absent", {"spacenova.glb": entry({sha256: null})}, {}],
    ["digest not hex", {"spacenova.glb": entry({sha256: "NOTAHASH"})}, {}],
    ["digest uppercase", {"spacenova.glb": entry({sha256: EXPECTED.toUpperCase()})}, {}],
    ["bytes replaced", {"spacenova.glb": entry({bytes: other.byteLength})}, {bytes: other}],
    ["bytes unreadable", {"spacenova.glb": entry()}, {bytes: null}],
    ["filename absent", {"spacenova.glb": entry()}, {filename: null}],
  ]
  for (const [label, assets, overrides] of cases) {
    const verdict = await verify(assets, overrides)
    assert.equal(verdict.ok, false, label)
    assert.equal(typeof verdict.reason, "string", label)
    assert.ok(verdict.reason.length > 0, label)
  }
})

test("an inherited property is not an install record", async () => {
  const assets = Object.create({"spacenova.glb": entry()})
  const verdict = await verify(assets)
  assert.equal(verdict.ok, false)
})
