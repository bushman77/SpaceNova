// Local native desktop adapter. No synthetic keyboard events or server protocol changes.
const clamp = (value, min, max) => Number.isFinite(value) ? Math.max(min, Math.min(max, value)) : 0
export function shapeAxis(value, deadZone = 0.10, exponent = 1.5) {
  value = clamp(value, -1, 1)
  return Math.sign(value) * Math.pow(Math.max(0, (Math.abs(value) - deadZone) / (1 - deadZone)), exponent)
}
export function flightGamepadInput(sample) {
  return {
    yaw: shapeAxis(sample.left_x),
    pitch: shapeAxis(sample.left_y),
    roll: Number(sample.rb === true) - Number(sample.lb === true),
    throttle: shapeAxis(clamp(sample.rt, 0, 1) - clamp(sample.lt, 0, 1), 0.10, 1),
    fire: sample.r3 === true,
  }
}

// Gilrs stick Y is positive upwards. The server accepts signed analog walking axes.
export function stationGamepadInput(sample) {
  const axis = value => Math.round(shapeAxis(value) * 100) / 100 || 0
  return {forward: axis(sample.left_y), strafe: axis(sample.left_x),
    turn: axis(sample.right_x), pitch: axis(sample.right_y)}
}

export class NativeFlightGamepad {
  constructor({controls, walking = null, flightEnabled = () => true, read, focused = () => true, now = () => performance.now()}) {
    Object.assign(this, {controls, walking, flightEnabled, read, focused, now})
    this.mode = null
    this.lastPoll = -Infinity
    this.pending = null
    this.armed = false
    this.id = null
    this.generation = 0
    this.fireHeld = false
    this.lastSample = -Infinity
  }

  currentMode() {
    if (!this.focused()) return null
    if (this.walking?.active()) return "walking"
    return this.flightEnabled() && this.controls.active() ? "flight" : null
  }

  allowed() { return this.currentMode() !== null }

  isFiring() {
    return this.mode === "flight" && this.currentMode() === "flight" &&
      this.armed && this.fireHeld && this.now() - this.lastSample < 150
  }

  suspend() {
    this.generation++
    this.armed = false
    this.id = null
    this.fireHeld = false
    this.lastSample = -Infinity
    this.controls.clearGamepadSteering({silent: !this.controls.active() || !this.flightEnabled()})
    this.walking?.clearGamepadInput()
    this.mode = null
  }

  tick(time) {
    const mode = this.currentMode()
    if (this.mode !== mode || (this.armed && this.now() - this.lastSample >= 150)) {
      this.suspend()
      this.mode = mode
    }
    if (!mode) return
    if (this.pending || time - this.lastPoll < 25) return
    this.lastPoll = time
    const generation = this.generation
    const started = this.now()
    const task = Promise.resolve().then(() => this.read()).then(sample => {
      if (generation !== this.generation || this.currentMode() !== mode) return
      if (this.now() - started >= 150 || !sample?.connected) {
        this.suspend()
        return
      }
      if (this.id !== sample.id) {
        this.suspend()
        this.id = sample.id
        this.mode = mode
      }
      this.lastSample = this.now()
      const input = mode === "walking" ? stationGamepadInput(sample) : flightGamepadInput(sample)
      // Require all flight inputs neutral after login, focus loss, menus or hotplug.
      if (!this.armed) {
        this.armed = !Object.values(input).some(Boolean)
        return
      }
      if (mode === "walking") {
        this.walking.setGamepadInput(input)
        return
      }
      this.fireHeld = input.fire
      this.controls.setGamepadSteering(input)
      this.controls.stepGamepadThrottle(input.throttle, this.now())
    }).catch(() => {
      if (generation === this.generation) this.suspend()
    }).finally(() => { if (this.pending === task) this.pending = null })
    this.pending = task
    return task
  }
}
