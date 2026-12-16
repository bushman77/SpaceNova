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
export function stationGamepadInput(sample, layout = "left_turn") {
  const axis = value => Math.round(shapeAxis(value) * 100) / 100 || 0
  const leftTurn = layout !== "right_turn"
  return {forward: axis(sample.left_y), strafe: axis(leftTurn ? sample.right_x : sample.left_x),
    turn: axis(leftTurn ? sample.left_x : sample.right_x), pitch: axis(sample.right_y)}
}

export function dialogueGamepadInput(sample) {
  const up = sample.dpad_up === true
  const down = sample.dpad_down === true
  const y = clamp(sample.left_y, -1, 1)
  return {
    direction: up || down ? Number(down) - Number(up) : y > 0.55 ? -1 : y < -0.55 ? 1 : 0,
    confirm: sample.a === true,
    cancel: sample.b === true,
    interact: sample.r3 === true,
  }
}

export class NativeFlightGamepad {
  constructor({controls, walking = null, dialogue = null, onInteract = () => {}, flightEnabled = () => true, walkingLayout = () => "left_turn", onSample = () => {}, read, focused = () => true, now = () => performance.now()}) {
    Object.assign(this, {controls, walking, dialogue, onInteract, flightEnabled, walkingLayout, onSample, read, focused, now})
    this.interactHeld = false
    this.mode = null
    this.lastPoll = -Infinity
    this.pending = null
    this.armed = false
    this.id = null
    this.generation = 0
    this.fireHeld = false
    this.walkingFireHeld = false
    this.lastSample = -Infinity
  }

  currentMode() {
    if (!this.focused()) return null
    if (this.dialogue?.active()) return "dialogue"
    if (this.walking?.active()) return "walking"
    return this.flightEnabled() && this.controls.active() ? "flight" : null
  }

  allowed() { return this.currentMode() !== null }

  isFiring() {
    return this.mode === "flight" && this.currentMode() === "flight" &&
      this.armed && this.fireHeld && this.now() - this.lastSample < 150
  }

  isWalkingFiring() {
    return this.mode === "walking" && this.currentMode() === "walking" &&
      this.armed && this.walkingFireHeld && this.now() - this.lastSample < 150
  }

  suspend() {
    this.generation++
    this.onSample(null)
    this.armed = false
    this.id = null
    this.fireHeld = false
    this.walkingFireHeld = false
    this.lastSample = -Infinity
    this.controls.clearGamepadSteering({silent: !this.controls.active() || !this.flightEnabled()})
    this.walking?.clearGamepadInput()
    this.dialogue?.reset()
    this.interactHeld = false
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
      this.onSample(sample)
      const input = mode === "dialogue" ? dialogueGamepadInput(sample) :
        mode === "walking" ? {...stationGamepadInput(sample, this.walkingLayout()), interact: sample.r3 === true,
          fire: sample.rb === true || clamp(sample.rt,0,1) > .55} :
        flightGamepadInput(sample)
      // Require neutral input after mode changes, focus loss or hotplug. A held
      // R3 that opened dialogue must be released before any menu action.
      if (!this.armed) {
        this.armed = !Object.values(input).some(Boolean)
        return
      }
      if (mode === "dialogue") {
        this.dialogue.input(input)
        return
      }
      if (mode === "walking") {
        const pressed = input.interact && !this.interactHeld
        this.interactHeld = input.interact
        this.walkingFireHeld = input.fire
        this.walking.setGamepadInput(input)
        if (pressed) this.onInteract()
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
