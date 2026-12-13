// Presentation-only laser snapshots for the authenticated desktop -> headset
// gateway. No collision, damage or firing commands cross this boundary.
const MAX_BEAMS = 32
const MAX_BEAM_MS = 550
const MAX_FEEDBACK_MS = 1600
const validId = id => Number.isSafeInteger(id) && id > 0
const point = p => {
  if (!p) return null
  const {x, y, z = 0} = p
  return [x, y, z].every(n => Number.isFinite(n) && Math.abs(n) <= 1e12)
    ? {x, y, z} : null
}
const shooter = id => typeof id === "string" && id.length > 0 && id.length <= 96
  ? id : null

export class GatewayCombatPublisher {
  constructor() {
    this.sequence = 0
    this.clear()
  }
  clear() {
    this.beams = []
    this.feedback = null
  }
  add(rays, shooterId, hostile, at, duration, preview = false) {
    if (!shooter(shooterId) || !Number.isFinite(at) ||
        !(duration > 0 && duration <= MAX_BEAM_MS)) return
    this.beams = this.beams.filter(b => b.expiresAt > at)
    for (const ray of rays) {
      const from = point(ray.from), to = point(ray.to)
      if (!from || !to) continue
      this.beams.push({id: ++this.sequence, shooterId, from, to,
        side: ray.side === "left" || ray.side === "right" ? ray.side : null,
        hit: !preview && ray.hit === true, hostile: hostile === true,
        preview, duration, startedAt: at, expiresAt: at + duration})
    }
    this.beams = this.beams.slice(-MAX_BEAMS)
  }
  removePreview(at) {
    this.beams = this.beams.filter(b => !(b.preview && b.startedAt === at))
  }
  confirm(hit, at) {
    this.feedback = {id: ++this.sequence, hit: hit === true, at}
  }
  snapshot(mapId, now) {
    this.beams = this.beams.filter(b => b.expiresAt > now)
    const beams = this.beams.map(b => ({
      id: b.id, shooter_id: b.shooterId, from: b.from, to: b.to,
      side: b.side, hit: b.hit, hostile: b.hostile,
      duration_ms: b.duration,
      remaining_ms: Math.min(b.duration, b.expiresAt - now),
    }))
    const f = this.feedback
    const remaining = f ? Math.min(MAX_FEEDBACK_MS, f.at + MAX_FEEDBACK_MS - now) : 0
    if (remaining <= 0) this.feedback = null
    return {map_id: mapId, beams, feedback: remaining > 0
      ? {id: f.id, hit: f.hit, remaining_ms: remaining} : null}
  }
}

// Full active-effect snapshots, not a queue of shot events. IDs let the
// receiver retain the earliest expiry on repeated/coalesced frames; clocks
// are independent, so only relative lifetimes are transmitted.
export class GatewayCombatReceiver {
  constructor() { this.clear() }
  clear() {
    this.expiries = new Map()
    this.feedback = null
  }
  apply(input, mapId, now) {
    if (!input || input.map_id !== mapId || !Array.isArray(input.beams)) {
      this.clear()
      return {beams: [], feedback: null}
    }
    const next = new Map(), beams = []
    for (const b of input.beams.slice(0, MAX_BEAMS)) {
      const from = point(b?.from), to = point(b?.to)
      if (!validId(b?.id) || next.has(b.id) || !shooter(b.shooter_id) ||
          !from || !to || !(b.duration_ms > 0 && b.duration_ms <= MAX_BEAM_MS) ||
          !Number.isFinite(b.duration_ms) || !Number.isFinite(b.remaining_ms) ||
          !(b.remaining_ms > 0 && b.remaining_ms <= b.duration_ms)) continue
      const expiresAt = Math.min(this.expiries.get(b.id) ?? Infinity, now + b.remaining_ms)
      next.set(b.id, expiresAt)
      if (expiresAt <= now) continue
      beams.push({from, to, shooterId: b.shooter_id,
        side: b.side === "left" || b.side === "right" ? b.side : null,
        hit: b.hit === true, hostile: b.hostile === true,
        startedAt: expiresAt - b.duration_ms, expiresAt})
    }
    this.expiries = next
    const f = input.feedback
    if (validId(f?.id) && typeof f.hit === "boolean" &&
        Number.isFinite(f.remaining_ms) && f.remaining_ms > 0 && f.remaining_ms <= MAX_FEEDBACK_MS) {
      const expiry = Math.min(this.feedback?.id === f.id ? this.feedback.expiry : Infinity,
        now + f.remaining_ms)
      this.feedback = {id: f.id, expiry, hit: f.hit}
    } else this.feedback = null
    return {beams, feedback: this.feedback?.expiry > now
      ? {hit: this.feedback.hit, at: this.feedback.expiry - MAX_FEEDBACK_MS} : null}
  }
}
