// OPT-006C, consuming side. `ai3d install-ship` records what it actually
// installed in .ai3d-install.json beside the GLB. The game verifies the bytes
// it holds against that record before parsing them, so a stale, truncated,
// swapped or hand-dropped asset never reaches the renderer.
//
// Producing side: ai3d/runtime_install.py and ai3d/ship_install.py.
// Schema and field names are theirs; do not rename them on this side.
export const RECEIPT_SCHEMA = "ai3d.install_receipt.v1"
export const RECEIPT_FILENAME = ".ai3d-install.json"

const SHA256_HEX = /^[0-9a-f]{64}$/

// The receipt sits beside the asset, so both paths derive from the one the
// allowlist resolved. Nothing here assumes a fixed asset directory.
export function receiptLocation(assetPath) {
  if (typeof assetPath !== "string") return null
  const slash = assetPath.lastIndexOf("/")
  if (slash < 0) return null
  const filename = assetPath.slice(slash + 1)
  if (!filename) return null
  return {filename, receiptPath: assetPath.slice(0, slash + 1) + RECEIPT_FILENAME}
}

// A receipt that is absent, unreadable or of an unknown schema yields null,
// which every caller treats as "cannot verify" rather than as "verified".
export function parseInstallReceipt(document) {
  if (document === null || typeof document !== "object" || Array.isArray(document)) return null
  if (document.schema !== RECEIPT_SCHEMA) return null
  const assets = document.assets
  if (assets === null || typeof assets !== "object" || Array.isArray(assets)) return null
  return assets
}

export async function digestHex(bytes) {
  // Matches the compiled-surface archive check; a webview without Web Crypto
  // must fail rather than skip verification.
  if (!globalThis.crypto?.subtle) throw Error("SHA-256 unavailable in this webview")
  const digest = await crypto.subtle.digest("SHA-256", bytes)
  return Array.from(new Uint8Array(digest), byte => byte.toString(16).padStart(2, "0")).join("")
}

// Returns a verdict instead of throwing: the caller's fallback is the
// procedural hull, and a refusal is an ordinary outcome, not an error.
//
// `validated` reports whether install-ship enforced a runtime manifest. Studio
// does not write the manifest yet, so an unvalidated install is reported and
// allowed, exactly as the install side chose. Identity, by contrast, is
// enforced: the recorded SHA-256 and byte length must match the bytes in hand.
export async function verifyInstalledAsset(assets, {modelId, filename, bytes} = {}) {
  if (assets === null || typeof assets !== "object") {
    return {ok: false, reason: "no readable install receipt beside the asset"}
  }
  if (typeof filename !== "string" || !Object.hasOwn(assets, filename)) {
    return {ok: false, reason: `install receipt has no entry for ${filename}`}
  }
  const entry = assets[filename]
  if (entry === null || typeof entry !== "object" || Array.isArray(entry)) {
    return {ok: false, reason: `install receipt entry for ${filename} is not an object`}
  }
  if (entry.runtime_id !== modelId) {
    return {ok: false, reason: `receipt entry for ${filename} records runtime ID ${JSON.stringify(entry.runtime_id)}, not ${JSON.stringify(modelId)}`}
  }
  const length = bytes?.byteLength
  if (!Number.isInteger(length)) {
    return {ok: false, reason: "asset bytes are not a readable buffer"}
  }
  if (!Number.isInteger(entry.bytes) || entry.bytes !== length) {
    return {ok: false, reason: `asset is ${length} bytes; receipt records ${JSON.stringify(entry.bytes)}`}
  }
  if (typeof entry.sha256 !== "string" || !SHA256_HEX.test(entry.sha256)) {
    return {ok: false, reason: "receipt does not record a SHA-256 digest"}
  }
  const hash = await digestHex(bytes)
  if (hash !== entry.sha256) {
    return {ok: false, reason: "installed asset does not match its recorded SHA-256; reinstall it with ai3d install-ship"}
  }
  return {
    ok: true,
    validated: entry.validated === true,
    revision: Number.isInteger(entry.manifest_revision) ? entry.manifest_revision : null,
  }
}
