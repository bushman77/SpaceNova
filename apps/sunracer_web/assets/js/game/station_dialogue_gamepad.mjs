// A discrete, edge-triggered menu controller. Never fabricates keyboard events
// or sends dialogue payloads: the existing topic buttons own the actions.
export class StationDialogueGamepad {
  constructor({active, options, canConfirm, onCancel, activeElement = () => null}) {
    Object.assign(this, {active, options, canConfirm, onCancel, activeElement})
    this.selected = null
    this.previous = {}
  }

  select(button) {
    if (this.selected !== button) {
      this.selected?.removeAttribute("data-gamepad-selected")
      this.selected = button || null
      if (this.selected) {
        this.selected.setAttribute("data-gamepad-selected", "")
        this.selected.focus({preventScroll: true})
        this.selected.scrollIntoView?.({block: "nearest"})
      }
    }
  }

  reset() {
    this.select(null)
    this.previous = {}
  }

  input({direction = 0, confirm = false, cancel = false} = {}) {
    if (!this.active()) {
      this.reset()
      return
    }
    const prev = this.previous
    this.previous = {direction, confirm, cancel}
    if (cancel && !prev.cancel) {
      this.onCancel()
      this.reset()
      return
    }
    const choices = Array.from(this.options()).filter(button => !button.disabled && !button.hidden)
    const focused = this.activeElement()
    if (choices.includes(focused) && focused !== this.selected) this.select(focused)
    if (!choices.includes(this.selected)) this.select(choices[0] || null)
    if (!choices.length) return
    if (direction && direction !== prev.direction) {
      const index = choices.indexOf(this.selected)
      this.select(choices[(index + direction + choices.length) % choices.length])
    }
    if (confirm && !prev.confirm && this.canConfirm()) this.selected?.click()
  }
}
