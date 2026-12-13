import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"

test("launcher provides direct recovery before launching or signing in", () => {
  const html = readFileSync(new URL("../ui/index.html", import.meta.url), "utf8")
  const js = readFileSync(new URL("../ui/launcher.mjs", import.meta.url), "utf8")
  assert.match(html, /<button type="button" id="reset-password" class="secondary">Reset password<\/button>/)
  assert.match(js, /resetPassword\.addEventListener\("click", \(\) => navigateTo\(passwordResetUrl\)\)/)
})

test("main launcher never navigates to a remote account page", () => {
  const launcher = readFileSync(new URL("../ui/launcher.mjs", import.meta.url), "utf8")
  const bootstrap = readFileSync(new URL("../ui/native_bootstrap.mjs", import.meta.url), "utf8")
  const main = readFileSync(new URL("../src-tauri/src/main.rs", import.meta.url), "utf8")
  const network = readFileSync(new URL("../src-tauri/src/network.rs", import.meta.url), "utf8")
  const config = JSON.parse(readFileSync(new URL("../src-tauri/tauri.conf.json", import.meta.url), "utf8"))
  assert.match(launcher, /invoke\("open_account_page", \{destination\}\)/)
  assert.doesNotMatch(launcher, /window\.location\.assign\(destination\)/)
  assert.match(bootstrap, /invoke\("open_account_page"/)
  assert.match(main, /let allowed = network::bundled_url\(url\)/)
  assert.match(network, /WebviewWindowBuilder::new\(&app, "account", WebviewUrl::External\(url\)\)/)
  assert.deepEqual(config.app.security.capabilities[0].windows, ["main"])
  assert.equal(config.app.security.capabilities[0].remote, undefined)
  assert.ok(config.app.security.capabilities[0].permissions.includes("allow-open-account-page"))
  assert.doesNotMatch(network, /SPACENOVA_USE_SOCKS_TUNNEL/)
})

test("native recovery is independent of the webview and Linux proxy excludes local hosts", () => {
  const main = readFileSync(new URL("../src-tauri/src/main.rs", import.meta.url), "utf8")
  const network = readFileSync(new URL("../src-tauri/src/network.rs", import.meta.url), "utf8")
  assert.match(main, /Submenu::with_items\(app, "Connection recovery"/)
  assert.match(main, /network::reset_proxy\(&handle\)/)
  assert.match(network, /save\(app, &NetworkSettings::default\(\)\)/)
  assert.match(network, /NetworkProxySettings::new\(Some\(proxy.as_str\(\)\), &\["localhost", "tauri.localhost", "ipc.localhost", "127.0.0.1", "::1"\]\)/)
  assert.match(network, /view.load_uri\("tauri:\/\/localhost\/index.html"\)/)
})

test("desktop development uses staged app assets instead of an HTTP dev server", () => {
  const pkg = JSON.parse(readFileSync(new URL("../package.json", import.meta.url), "utf8"))
  assert.equal(pkg.scripts.dev, "tauri dev --no-dev-server")
})
