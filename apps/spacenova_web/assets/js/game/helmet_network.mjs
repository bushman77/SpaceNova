// The phone cannot resolve the laptop's localhost. Keep the browser's
// scheme/port and substitute a server-discovered LAN address when necessary.
const loopback = new Set(["localhost", "127.0.0.1", "[::1]", "::1"])

export function chooseHelmetOrigin(pageOrigin, networkHosts = []) {
  let page
  try {
    page = new URL(pageOrigin)
  } catch (_error) {
    return ""
  }

  if (!loopback.has(page.hostname.toLowerCase())) return page.origin

  const candidate = networkHosts.find(host =>
    typeof host === "string" && /^[a-zA-Z0-9.-]+$/.test(host) &&
    !loopback.has(host.toLowerCase())
  )
  if (!candidate) return ""

  try {
    page.hostname = candidate
    return page.origin
  } catch (_error) {
    return ""
  }
}

/**
 * The standalone Tauri client uses localhost HTTP for world traffic, but the
 * Galaxy HMD requires HTTPS to access motion sensors. Prefer the explicit
 * server-advertised phone origin only if it matches an actual discovered LAN
 * interface; otherwise retain the existing documented HTTP pairing behavior.
 */
export function helmetPairingOrigin(pageOrigin, networkHosts = [], lanHttpsOrigin = null) {
  const fallback = chooseHelmetOrigin(pageOrigin, networkHosts)
  if (typeof lanHttpsOrigin !== "string" || !lanHttpsOrigin) return fallback
  try {
    const endpoint = new URL(lanHttpsOrigin)
    if (endpoint.protocol !== "https:" || endpoint.port !== "4443" ||
        endpoint.username || endpoint.password ||
        endpoint.pathname !== "/" || endpoint.search || endpoint.hash ||
        !networkHosts.includes(endpoint.hostname)) return fallback
    return endpoint.origin
  } catch (_error) {
    return fallback
  }
}

// The selected multiplayer server and the laptop's headset gateway are
// different origins in an installed client. Only loopback server connections
// may use the legacy Phoenix-on-this-laptop discovery contract.
export function nativeRemoteHelmetMode(nativeClient, serverOrigin) {
  if (!nativeClient) return false
  try {
    return !loopback.has(new URL(serverOrigin).hostname.toLowerCase())
  } catch {
    return true // fail closed rather than assume the server owns our LAN
  }
}

// Native IPC supplies an IPv4 address, not an arbitrary URL. This is a
// suggestion only: never make it a pairing destination until a gateway runs.
export function localHelmetGatewayOrigin(address) {
  if (typeof address !== "string") return null
  const parts = address.split(".")
  if (parts.length !== 4 || !parts.every(part =>
    /^(0|[1-9][0-9]{0,2})$/.test(part) && Number(part) <= 255)) return null
  const [a, b, , d] = parts.map(Number)
  if (d === 0 || d === 255 || !(a === 10 || (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127))) return null
  return "https://" + address + ":4460"
}
