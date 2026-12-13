import test from "node:test"
import assert from "node:assert/strict"
import {
  DEFAULT_SERVER_URL, LOCAL_SERVER_URL, serverOrigin,
  gameUrl, registrationUrl, passwordResetUrl, homeUrl, destinationUrl, initialServerOrigin
} from "../ui/server_url.mjs"

test("default launches the live SpaceNova server", () => {
  assert.equal(DEFAULT_SERVER_URL, "https://spacenova.info")
  assert.equal(gameUrl(DEFAULT_SERVER_URL), "https://spacenova.info/play")
  assert.equal(registrationUrl(DEFAULT_SERVER_URL), "https://spacenova.info/register")
  assert.equal(homeUrl(DEFAULT_SERVER_URL), "https://spacenova.info/")
})

test("the local development server supports registration and gameplay", () => {
  assert.equal(LOCAL_SERVER_URL, "http://127.0.0.1:4000")
  assert.equal(gameUrl(LOCAL_SERVER_URL), "http://127.0.0.1:4000/play")
  assert.equal(registrationUrl(LOCAL_SERVER_URL), "http://127.0.0.1:4000/register")
  assert.equal(homeUrl("http://localhost:4000/"), "http://localhost:4000/")
  assert.equal(gameUrl("http://[::1]:4000"), "http://[::1]:4000/play")
})

test("remote game servers require HTTPS", () => {
  assert.equal(gameUrl("https://game.example.org:4000"), "https://game.example.org:4000/play")
  assert.throws(() => gameUrl("http://game.example.org:4000"), /HTTPS/)
  assert.throws(() => registrationUrl("http://192.168.1.5:4000"), /HTTPS/)
})

test("rejects schemes, embedded credentials and arbitrary routes", () => {
  for (const value of [
    "", "https://user:pass@game.example.org", "https://game.example.org:4000/equipment",
    "https://game.example.org:4000/?token=abc", "https://game.example.org:4000/#fragment",
    "javascript:alert(1)", "file:///etc/passwd", "not a url"
  ]) {
    assert.throws(() => serverOrigin(value), value)
  }
  for (const route of ["/verify-account", "/logout", "//other.example.org", "/equipment"]) {
    assert.throws(() => destinationUrl(DEFAULT_SERVER_URL, route), /Unsupported/)
  }
})

test("migrates launcher origins saved by older builds", () => {
  assert.equal(initialServerOrigin(null), DEFAULT_SERVER_URL)
  assert.equal(initialServerOrigin("https://spacenova.info"), DEFAULT_SERVER_URL)
  assert.equal(initialServerOrigin("https://sunracer.ddns.net"), DEFAULT_SERVER_URL)
  assert.equal(initialServerOrigin("https://sunracer.ddns.net:443"), DEFAULT_SERVER_URL)
  assert.equal(initialServerOrigin("https://sunracer.ddns.net:4000"), DEFAULT_SERVER_URL)
  assert.equal(initialServerOrigin("https://spacenova.info:4000"), "https://spacenova.info:4000")
  assert.equal(initialServerOrigin("http://127.0.0.1"), LOCAL_SERVER_URL)
  assert.equal(initialServerOrigin("http://localhost"), "http://localhost:4000")
  assert.equal(initialServerOrigin("https://example.org:4000"), "https://example.org:4000")
})

test("permits Caddy HTTPS on 443 and direct TLS on 4000", () => {
  assert.equal(gameUrl("https://spacenova.info"), "https://spacenova.info/play")
  assert.equal(gameUrl("https://spacenova.info:443"), "https://spacenova.info/play")
  assert.equal(gameUrl("https://spacenova.info:4000"), "https://spacenova.info:4000/play")
  assert.throws(() => gameUrl("https://game.example.org:4500"), /443 or direct TLS/)
  assert.throws(() => gameUrl("http://127.0.0.1"), /port 4000/)
  assert.throws(() => gameUrl("http://localhost:80"), /port 4000/)
})

test("canonicalizes whitespace and hostname", () => {
  assert.equal(serverOrigin("  HTTPS://GAME.EXAMPLE.ORG:4000/  "), "https://game.example.org:4000")
})

test("password recovery uses selected server and existing origin validation", () => {
  assert.equal(passwordResetUrl(DEFAULT_SERVER_URL), "https://spacenova.info/forgot-password")
  assert.equal(passwordResetUrl(LOCAL_SERVER_URL), "http://127.0.0.1:4000/forgot-password")
  assert.equal(passwordResetUrl("https://game.example.org:4000"), "https://game.example.org:4000/forgot-password")
  assert.throws(() => passwordResetUrl("http://game.example.org:4000"), /HTTPS/)
  assert.throws(() => passwordResetUrl("https://user:pass@game.example.org"), /credentials/)
  assert.throws(() => destinationUrl(DEFAULT_SERVER_URL, "/reset-password?token=x"), /Unsupported/)
})
