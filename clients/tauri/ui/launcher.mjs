import {
  DEFAULT_SERVER_URL, LOCAL_SERVER_URL, registrationUrl, passwordResetUrl, homeUrl, serverOrigin,
  initialServerOrigin
} from "./server_url.mjs"
import {probeNativeServer} from "./server_probe.mjs"
import {bindClientUpdate} from "./client_update.mjs"
import {checkGameContent,worldAssetError} from "./game/world_assets.mjs"

bindClientUpdate(document.querySelector("#check-client-update"),
  document.querySelector("#client-update-status"), () => window.__TAURI__?.core?.invoke)

const input = document.querySelector("#server-url")
const form = document.querySelector("#connect-form")
const error = document.querySelector("#error")
const local = document.querySelector("#use-local")
const register = document.querySelector("#register-pilot")
const resetPassword = document.querySelector("#reset-password")
const homepage = document.querySelector("#visit-home")
const preview = document.querySelector("#preview-local")
const probe = document.querySelector("#probe-native-server")
const probeResult = document.querySelector("#probe-result")
const storageKey = "sbs-space-server-origin"
const connection = document.querySelector("#selected-server")
const saveServer = document.querySelector("#save-server")
const publicServer = document.querySelector("#use-public")

try {
  input.value = initialServerOrigin(localStorage.getItem(storageKey))
} catch {
  input.value = DEFAULT_SERVER_URL
}

function selectServer(value) {
  error.hidden = true
  const origin = serverOrigin(value)
  localStorage.setItem(storageKey, origin)
  sessionStorage.setItem("spacenova-native-server", origin)
  input.value = origin
  connection.textContent = origin
  return origin
}
function saveSelection(value) {
  try { selectServer(value); void refreshContent() }
  catch (cause) {
    error.textContent = cause.message || "Unable to save the server address."
    error.hidden = false
  }
}
connection.textContent = input.value
local.addEventListener("click", () => saveSelection(LOCAL_SERVER_URL))
publicServer.addEventListener("click", () => saveSelection(DEFAULT_SERVER_URL))
saveServer.addEventListener("click", () => saveSelection(input.value))
input.addEventListener("change", () => saveSelection(input.value))

async function navigateTo(destinationFor) {
  error.hidden = true
  try {
    const destination = destinationFor(selectServer(input.value))
    const invoke = window.__TAURI__?.core?.invoke
    if (!invoke) throw Error("Open this page from the installed desktop client.")
    await invoke("open_account_page", {destination})
  } catch (cause) {
    error.textContent = cause?.message || String(cause)
    error.hidden = false
  }
}

const play=document.querySelector("#play-game")
const download=document.querySelector("#world-download")
const progress=document.querySelector("#world-download-progress")
const percent=document.querySelector("#world-download-percent")
const worldStatus=document.querySelector("#world-asset-status")
let checkingWorld=false
let contentReady=false

function waitingForContent(message){
  contentReady=false
  play.disabled=true
  play.hidden=true
  download.hidden=false
  progress.value=0
  percent.textContent="0%"
  worldStatus.textContent=message
}

async function verifyLocalWorld(){
  waitingForContent("Checking game content availability…")
  try{
    const mode=await checkGameContent(serverOrigin(input.value))
    contentReady=true
    download.hidden=true
    play.hidden=false
    play.disabled=false
    play.querySelector("span").textContent=mode==="local_playtest"?"Local dev playtest":"Play"
    return true
  }catch(cause){
    waitingForContent(worldAssetError(cause))
    return false
  }
}

let refreshPending=false
async function refreshContent(){
  if(checkingWorld){refreshPending=true;return}
  checkingWorld=true
  try{
    do{
      refreshPending=false
      await verifyLocalWorld()
    }while(refreshPending)
  }finally{checkingWorld=false}
}
void refreshContent()

// Do not launch until the published content gate has passed. No remote
// catalog request, fake byte progress or manual file picker in this phase.
form.addEventListener("submit", async event => {
  event.preventDefault()
  if(checkingWorld||!contentReady)return
  error.hidden = true
  checkingWorld=true
  try {
    selectServer(input.value)
    if(!await verifyLocalWorld())return
    window.location.assign("./game.html")
  } catch (cause) {
    error.textContent = cause?.message || String(cause)
    error.hidden = false
  } finally {checkingWorld=false}
})
register.addEventListener("click", () => navigateTo(registrationUrl))
resetPassword.addEventListener("click", () => navigateTo(passwordResetUrl))
homepage.addEventListener("click", () => navigateTo(homeUrl))

// Explicit offline smoke check; no remote navigation or pilot credentials.
preview.addEventListener("click", () => window.location.assign("./preview.html"))

// Check the native CORS/JSON path without passwords or tokens.
// The result is visible in the launcher; developer tools are not needed.
probe.addEventListener("click", async () => {
  probe.disabled = true
  probeResult.hidden = false
  probeResult.textContent = "Checking server connectivity from the installed game client…"
  probeResult.style.color = ""
  try {
    const result = await probeNativeServer(input.value)
    probeResult.textContent = result.message
    probeResult.style.color = result.ok ? "#6ee7b7" : "#fda4af"
  } catch (error) {
    probeResult.textContent = error?.message || "Invalid server address."
    probeResult.style.color = "#fda4af"
  } finally {
    probe.disabled = false
  }
})
