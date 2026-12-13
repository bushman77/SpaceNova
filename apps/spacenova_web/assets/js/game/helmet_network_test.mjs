import test from "node:test"
import assert from "node:assert/strict"
import {chooseHelmetOrigin, helmetPairingOrigin, nativeRemoteHelmetMode, localHelmetGatewayOrigin} from "./helmet_network.mjs"

test("localhost pairing URLs use the laptop LAN address, retaining port", () => {
  assert.equal(chooseHelmetOrigin("http://localhost:4000", ["192.168.1.56", "10.0.0.5"]),
    "http://192.168.1.56:4000")
  assert.equal(chooseHelmetOrigin("http://127.0.0.1:4000", ["10.0.0.5"]),
    "http://10.0.0.5:4000")
})

test("network-resolvable URLs remain unchanged", () => {
  assert.equal(chooseHelmetOrigin("https://game.example.net", ["192.168.1.56"]),
    "https://game.example.net")
  assert.equal(chooseHelmetOrigin("http://192.168.0.7:4000", ["192.168.1.56"]),
    "http://192.168.0.7:4000")
})

test("do not create a misleading localhost QR code without an LAN address", () => {
  assert.equal(chooseHelmetOrigin("http://localhost:4000", []), "")
  assert.equal(chooseHelmetOrigin("http://localhost:4000", ["127.0.0.1"]), "")
  assert.equal(chooseHelmetOrigin("http://localhost:4000", ["http://evil.site/path"]), "")
})

test("native HMD pairing prefers configured, reachable LAN HTTPS, independently of Tauri localhost", () => {
  const hosts = ["192.168.0.48", "10.0.0.5"]
  assert.equal(helmetPairingOrigin("http://127.0.0.1:4000", hosts,
    "https://192.168.0.48:4443"), "https://192.168.0.48:4443")
  assert.equal(helmetPairingOrigin("http://127.0.0.1:4000", hosts,
    "https://192.168.1.123:4443"), "http://192.168.0.48:4000")
  assert.equal(helmetPairingOrigin("http://127.0.0.1:4000", hosts, null),
    "http://192.168.0.48:4000")
  assert.equal(helmetPairingOrigin("http://127.0.0.1:4000", hosts,
    "https://192.168.0.48:4443/helmet?pair=secret"), "http://192.168.0.48:4000")
  assert.equal(helmetPairingOrigin("http://127.0.0.1:4000", hosts,
    "http://192.168.0.48:4443"), "http://192.168.0.48:4000")
})

test("native production pairing never assumes the remote Phoenix server owns the laptop LAN", () => {
  assert.equal(nativeRemoteHelmetMode(true, "https://spacenova.info"), true)
  assert.equal(nativeRemoteHelmetMode(true, "https://192.168.0.99:4000"), true)
  assert.equal(nativeRemoteHelmetMode(true, "http://127.0.0.1:4000"), false)
  assert.equal(nativeRemoteHelmetMode(true, "http://localhost:4000"), false)
  assert.equal(nativeRemoteHelmetMode(true, "bad origin"), true)
  assert.equal(nativeRemoteHelmetMode(false, "https://spacenova.info"), false)
})

test("native LAN suggestion is restricted to canonical private IPv4 addresses", () => {
  for (const address of ["192.168.0.48", "10.0.0.5", "172.31.1.2", "100.64.0.2"]) {
    assert.equal(localHelmetGatewayOrigin(address), "https://" + address + ":4460")
  }
  for (const address of [null, "localhost", "127.0.0.1", "8.8.8.8", "192.168.0.0",
    "192.168.0.255", "192.168.0.256", "192.168.00.48", "192.168.0.48:4443",
    "https://192.168.0.48", "192.168.0.48/path"]) {
    assert.equal(localHelmetGatewayOrigin(address), null)
  }
})
