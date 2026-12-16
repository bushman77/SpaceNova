// Desktop-only, bounded control intentions for an authenticated docked pilot.
// MapServer owns position, speed, collision and room changes; the phone only
// renders the replicated station pose and independently tracks head motion.
const keys = new Set(["KeyW", "KeyA", "KeyS", "KeyD", "ArrowLeft", "ArrowRight"])
export const stationAxes = held => ({
  forward: Number(held.has("KeyW")) - Number(held.has("KeyS")),
  strafe: Number(held.has("KeyD")) - Number(held.has("KeyA")),
  turn: Number(held.has("ArrowRight")) - Number(held.has("ArrowLeft")),
})

export class StationWalkingControls {
  constructor({active, sendWalk, sendLook, canvas, immediateLook = () => false, win = window}) {
    this.active = active
    this.sendWalk = sendWalk
    this.sendLook = sendLook
    this.immediateLook = immediateLook
    this.canvas = canvas
    this.win = win
    this.held = new Set()
    this.sent = ""
    this.lastLookAt = -Infinity
    this.pendingLook = 0
    this.pendingPitch = 0
    this.gamepadAxes = {forward: 0, strafe: 0, turn: 0}
    this.gamepadPitch = 0
    this.lastGamepadLookAt = null
    this.fallbackPoint = null
  }

  start() {
    this.win.addEventListener("keydown", e => this.key(e, true), true)
    this.win.addEventListener("keyup", e => this.key(e, false), true)
    this.win.addEventListener("blur", () => this.release())
    this.win.document?.addEventListener("visibilitychange", () => {
      if (this.win.document.hidden) this.release()
    })
    this.win.document?.addEventListener("pointerlockchange", () => {
      this.fallbackPoint = null
      if (this.win.document.pointerLockElement !== this.canvas) {
        this.pendingLook = 0
        this.pendingPitch = 0
      }
    })
    this.canvas?.addEventListener("pointerdown", e => {
      if (!this.active() || (e.button !== 0 && !(e.button === 2 && this.immediateLook()))) return
      if (this.win.document?.pointerLockElement === this.canvas) return
      // Some native webviews delay pointer lock until the held button is
      // released. Track real on-canvas motion in the meantime, never a drag.
      if (Number.isFinite(e.clientX) && Number.isFinite(e.clientY))
        this.fallbackPoint = {x:e.clientX,y:e.clientY}
      try { this.canvas.requestPointerLock?.()?.catch?.(() => {}) } catch (_) {}
    })
    this.canvas?.addEventListener("dragstart", e => {
      if (this.active()) e.preventDefault()
    })
    this.canvas?.addEventListener("mouseleave", () => { this.fallbackPoint = null })
    this.win.addEventListener("keydown", e => {
      if (e.code === "Escape") {
        this.fallbackPoint = null
        this.pendingLook = this.pendingPitch = 0
      }
    }, true)
    this.win.addEventListener("mousemove", e => {
      if (!this.active()) return
      const locked = this.win.document?.pointerLockElement === this.canvas
      let dx = Number.isFinite(e.movementX) ? e.movementX : 0
      let dy = Number.isFinite(e.movementY) ? e.movementY : 0
      if (!locked) {
        if (!this.fallbackPoint || e.target !== this.canvas ||
            !Number.isFinite(e.clientX) || !Number.isFinite(e.clientY)) return
        dx = e.clientX - this.fallbackPoint.x
        dy = e.clientY - this.fallbackPoint.y
        this.fallbackPoint = {x:e.clientX,y:e.clientY}
      }
      if (!dx && !dy) return
      const now = this.win.performance?.now?.() ?? performance.now()
      this.pendingLook += dx * 0.0025
      this.pendingPitch -= dy * 0.0025
      if (this.immediateLook() || now - this.lastLookAt >= 40) this.flushLook(now)
    })
    return this
  }

  flushLook(now) {
    if (Math.abs(this.pendingLook) < 0.00001 && Math.abs(this.pendingPitch) < 0.00001) return
    const delta = Math.max(-0.35, Math.min(0.35, this.pendingLook))
    const pitch = Math.max(-0.35, Math.min(0.35, this.pendingPitch))
    // Discard any excess instead of replaying old mouse motion on future
    // frames. The camera stops as soon as the pointer stops moving.
    this.pendingLook = 0
    this.pendingPitch = 0
    this.lastLookAt = now
    this.sendLook({delta_yaw: delta, delta_pitch: pitch})
  }

  key(e, down) {
    if (!keys.has(e.code) || !this.active()) return false
    if (e.target?.closest?.("input,textarea,select,[contenteditable='true']")) return false
    e.preventDefault?.()
    e.stopImmediatePropagation?.()
    if (down) this.held.add(e.code)
    else this.held.delete(e.code)
    this.emit()
    return true
  }

  emit() {
    const keyboard = stationAxes(this.held)
    const axes = Object.fromEntries(Object.keys(keyboard).map(key =>
      [key, keyboard[key] || this.gamepadAxes[key]]))
    const key = JSON.stringify(axes)
    if (key !== this.sent) {
      this.sent = key
      this.sendWalk(axes)
    }
  }

  setGamepadInput({forward = 0, strafe = 0, turn = 0, pitch = 0} = {}) {
    if (!this.active()) return false
    const clamp = value => Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) || 0 : 0
    this.gamepadAxes = {forward: clamp(forward), strafe: clamp(strafe), turn: clamp(turn)}
    this.gamepadPitch = clamp(pitch)
    if (!this.gamepadPitch) this.lastGamepadLookAt = null
    this.emit()
    return true
  }

  clearGamepadInput() {
    const walking = Object.values(this.gamepadAxes).some(Boolean)
    this.gamepadAxes = {forward: 0, strafe: 0, turn: 0}
    this.gamepadPitch = 0
    this.lastGamepadLookAt = null
    if (walking) {
      if (this.active()) this.emit()
      else this.release()
    }
  }

  release() {
    this.gamepadAxes = {forward: 0, strafe: 0, turn: 0}
    this.gamepadPitch = 0
    this.lastGamepadLookAt = null
    if (this.held.size || this.sent) {
      this.held.clear()
      this.sent = ""
      this.sendWalk(stationAxes(this.held))
    }
    this.pendingLook = 0
    this.pendingPitch = 0
    this.fallbackPoint = null
  }

  frame(now) {
    if (!this.active()) {
      this.fallbackPoint = null
      this.clearGamepadInput()
      return
    }
    if (now - this.lastLookAt >= 40) this.flushLook(now)
    if (this.gamepadPitch) {
      if (this.lastGamepadLookAt === null) this.lastGamepadLookAt = now
      const elapsed = now - this.lastGamepadLookAt
      if (elapsed >= (this.immediateLook() ? 0 : 40)) {
        this.lastGamepadLookAt = now
        // 1.8 radians/sec at full deflection; never replay a stalled frame.
        this.sendLook({delta_yaw: 0, delta_pitch: this.gamepadPitch * Math.min(elapsed, 50) * 0.0018})
      }
    }
  }
}
