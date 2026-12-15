// Build-time staging only: package renderer/source and visual assets from the
// same Git revision as this desktop client. No network requests at runtime.
import {cp, mkdir, readdir, readFile, rm, writeFile} from "node:fs/promises"
import {createHash} from "node:crypto"
import {fileURLToPath} from "node:url"
import path from "node:path"
import {convertGameMarkup, nativeGameDocument} from "./native-game-markup.mjs"
import {stageSettlementPreview} from "./stage-settlement-preview.mjs"
import {verifyClaimMetadata} from "../../../apps/spacenova_web/assets/js/game/industrial_claim_asset.mjs"

export const clientRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
export const repoRoot = path.resolve(clientRoot, "../..")
export const outputRoot = path.join(clientRoot, "dist", "ui")
const moduleExtensions = new Set([".js", ".mjs"])
const localThreeImport = '"/game/vendor/three.module.js"'
const localGltfImport = '"/game/vendor/loaders/GLTFLoader.js"'
const threeFiles = [
  ["build/three.module.js", "three.module.js"],
  ["build/three.core.js", "three.core.js"],
  ["examples/jsm/loaders/GLTFLoader.js", "loaders/GLTFLoader.js"],
  ["examples/jsm/utils/BufferGeometryUtils.js", "utils/BufferGeometryUtils.js"],
  ["examples/jsm/utils/SkeletonUtils.js", "utils/SkeletonUtils.js"],
]

export function localizeGameImports(source) {
  // Avoid changing strings or user-generated content elsewhere in game files:
  // only quoted ES module specifiers in import/from statements are touched.
  return source.replace(
    /(\bfrom\s*|\bimport\s*)["']three\/addons\/loaders\/GLTFLoader\.js["']/g,
    (_match, prefix) => prefix + localGltfImport,
  ).replace(
    /(\bfrom\s*|\bimport\s*)["']three["']/g,
    (_match, prefix) => prefix + localThreeImport,
  )
}

export async function stageClient({
  sourceRoot = repoRoot,
  client = clientRoot,
  destination = outputRoot,
  includeNativeGame = true,
  previewPack = null,
  compiledDev = false,
  industrialPreview = false,
} = {}) {
  const uiSource = path.join(client, "ui")
  const gameSource = path.join(sourceRoot, "apps/spacenova_web/assets/js/game")
  const gameImages = path.join(sourceRoot, "apps/spacenova_web/priv/static/images/game")
  const landingImages = path.join(sourceRoot, "apps/spacenova_web/priv/static/images/landing")
  const titleCss = path.join(sourceRoot, "apps/spacenova_web/assets/css/spacenova-home.css")
  const threeSource = path.join(sourceRoot, "apps/spacenova_web/assets/node_modules/three")
  const vendor = path.join(destination, "game", "vendor")

  // Refuse to stage a partial runtime. Installing the web assets' locked npm
  // dependencies is an explicit build prerequisite (and a CI step).
  for (const [sourcePath] of threeFiles) {
    try {
      await readFile(path.join(threeSource, sourcePath))
    } catch {
      throw new Error(
        "Three.js vendor files are missing. Run: npm ci --prefix apps/spacenova_web/assets",
      )
    }
  }

  await rm(destination, {recursive: true, force: true})
  await mkdir(destination, {recursive: true})
  for (const entry of await readdir(uiSource, {withFileTypes: true})) {
    if (entry.isFile()) {
      await cp(path.join(uiSource, entry.name), path.join(destination, entry.name))
    }
  }

  const gameDestination = path.join(destination, "game")
  await mkdir(gameDestination, {recursive: true})
  let modules = 0
  for (const name of await readdir(gameSource)) {
    if (!moduleExtensions.has(path.extname(name)) || name.endsWith("_test.mjs")) continue
    const source = await readFile(path.join(gameSource, name), "utf8")
    await writeFile(path.join(gameDestination, name), localizeGameImports(source))
    modules += 1
  }

  await mkdir(vendor, {recursive: true})
  for (const [sourcePath, destinationPath] of threeFiles) {
    const target = path.join(vendor, destinationPath)
    await mkdir(path.dirname(target), {recursive: true})
    const source = await readFile(path.join(threeSource, sourcePath), "utf8")
    // Addon sources import the same Three.js instance as the main renderer.
    await writeFile(target, localizeGameImports(source))
  }
  await mkdir(path.join(destination, "images"), {recursive: true})
  await cp(gameImages, path.join(destination, "images", "game"), {recursive: true})

  // The launcher must use the approved shared title artwork and stylesheet offline.
  await cp(titleCss, path.join(destination, "spacenova-home.css"))
  await mkdir(path.join(destination, "images", "landing"), {recursive: true})
  for (const name of ["spacenova-space.webp", "sol-approach.svg"]) {
    await cp(path.join(landingImages, name), path.join(destination, "images", "landing", name))
  }

  if (includeNativeGame) {
    const publicAssets = path.join(sourceRoot, "apps/spacenova_web/priv/static/assets")
    const compiled = [
      ["native_game.js", "native_game.js"],
      ["helmet_gateway.js", "helmet_gateway.js"],
      ["css/app.css", "native_game.css"],
    ]
    for (const [from, to] of compiled) {
      try {
        await cp(path.join(publicAssets, from), path.join(destination, to))
      } catch (cause) {
        throw new Error("Native game assets are missing (" + from +
          "). Run: node clients/tauri/scripts/build-native-assets.mjs", {cause})
      }
    }
    const template = await readFile(path.join(sourceRoot,
      "apps/spacenova_web/lib/spacenova_web/controllers/game_html/show.html.heex"), "utf8")
    const gameHtml = nativeGameDocument(convertGameMarkup(template))
    await writeFile(path.join(destination, "game.html"), gameHtml)
  }

  if (compiledDev) {
    const zoneDir=path.join(sourceRoot,"assets/systems/sol/earth/zones/continental_gateway/revisions/0001")
    const manifest=JSON.parse(await readFile(path.join(zoneDir,"manifest.json"),"utf8"))
    const bytes=await readFile(path.join(zoneDir,"continental_gateway.eqg"))
    const sha=createHash("sha256").update(bytes).digest("hex")
    if(manifest.schema!=="spacenova.zone_candidate.v1"||manifest.status!=="candidate"||
      manifest.zone!=="continental_gateway"||manifest.revision!=="0001"||
      manifest.archive?.bytes!==bytes.length||manifest.archive?.sha256!==sha)
      throw Error("Local compiled zone archive does not match candidate manifest")
    const dir=path.join(destination,"zone-assets");await mkdir(dir,{recursive:true})
    await writeFile(path.join(dir,"continental_gateway.eqg"),bytes)
    console.log("Local compiled zone staged: "+sha)
  }
  if (industrialPreview) {
    const source=path.join(sourceRoot,"tmp/industrial-preview")
    const bytes=await readFile(path.join(source,"territorial-claim.glb"))
    const manifest=JSON.parse(await readFile(path.join(source,"territorial-claim.json"),"utf8"))
    verifyClaimMetadata(manifest,bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength))
    if(createHash("sha256").update(bytes).digest("hex")!==manifest.glb_sha256)throw Error("Local claim preview digest mismatch")
    const dir=path.join(destination,"industrial-preview");await mkdir(dir,{recursive:true})
    await writeFile(path.join(dir,"territorial-claim.glb"),bytes)
    await writeFile(path.join(dir,"territorial-claim.json"),JSON.stringify(manifest))
    console.log("Local uncommissioned Territorial Claim staged for offline inspection")
  }
  if (previewPack) {
    const result = await stageSettlementPreview({pack:previewPack,client,destination,
      collisionPath:path.join(sourceRoot,"tmp","ai3d_gateway.tsv")})
    console.log(`Local settlement preview: ${result.buildings} buildings, ${result.bytes} bytes`)
  }
  return {destination, modules}
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const previewPack = process.argv.includes('--dev') ? process.env.SPACENOVA_PREVIEW_PACK : null
  const compiledDev=process.argv.includes("--dev")&&process.env.SPACENOVA_EQG_DEV==="1"
  const industrialPreview=process.env.SPACENOVA_INDUSTRIAL_PREVIEW==="1"
  stageClient({previewPack,compiledDev,industrialPreview}).then(
    ({destination, modules}) =>
      console.log("SpaceNova: staged " + modules + " game modules and graphics in " + destination),
    error => { console.error(error); process.exitCode = 1 },
  )
}
