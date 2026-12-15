// Read-only personal inventory view. The server owns identity, counts,
// cargo capacity, credits and equipped slots; no mutation actions exist here.
const text = value => String(value ?? "")
export const creditLabel = value =>
  Number(value || 0).toLocaleString("en-CA") + " cr"

export const cargoRows = inventory =>
  (inventory?.cargo?.items || []).filter(item =>
    Number.isInteger(item.quantity) && item.quantity > 0)

export const equipmentRows = inventory =>
  (inventory?.equipment || []).filter(item =>
    Number.isInteger(item.quantity) && item.quantity > 0)

// Visual cells are not a storage limit: the server still enforces mass,
 // volume, ownership and stack limits. Expand the grid for every real stack.
export function inventoryCells(entries, columns = 6, minimum = 30) {
  const items = (entries || []).filter(item => item && Number.isInteger(item.quantity) && item.quantity > 0)
  const length = Math.max(minimum, Math.ceil(items.length / columns) * columns)
  return Array.from({length}, (_, index) => items[index] || null)
}

export const inventoryCondition = value =>
  Number.isInteger(value) && value >= 0 && value <= 10000 ? (value / 100).toFixed(value % 100 ? 1 : 0) + "%" : null

const glyphs = {equipment:"▣", tool:"⚒", material:"◆", component:"⚙",
  consumable:"✚", laser:"ϟ", generator:"◈", cargo:"▧"}
const glyph = category => glyphs[category] || "◇"
const prettyId = id => text(id).replaceAll("_", " ").toUpperCase()

export function installedRows(config, catalog = [], ship = null) {
  const byId = new Map(catalog.map(item => [item.id, item.name]))
  const defaultLaser = Number(ship?.base_damage) > 0
    ? (ship.id === 1 ? "Garnet" : "Built-in beam") +
      " · " + ship.base_damage + " damage (built-in)"
    : "Empty"
  const laser = (config?.slots?.laser || []).map((id, i) =>
    "Laser " + (i + 1) + ": " +
      (id ? byId.get(id) || prettyId(id) : defaultLaser))
  const generator = (config?.slots?.generator || []).map((id, i) =>
    "Generator " + (i + 1) + ": " + (id ? byId.get(id) || prettyId(id) : "Empty"))
  return [...laser, ...generator]
}

const row = label => {
  const li = document.createElement("li")
  li.className = "rounded-lg border border-slate-800/85 bg-slate-900/65 px-3 py-2 text-slate-200"
  li.textContent = label
  return li
}

export class PilotInventoryPanel {
  constructor({root, fetch, onOpen, onPreview} = {}) {
    this.root = root
    this.fetch = fetch
    this.onOpen = onOpen
    this.onPreview = onPreview
    this.opened = false
    this.busy = false
    this.seq = 0
    this.data = null
    this.tab = "personal"
    this.selectedId = null
    for (const button of root?.querySelectorAll?.("[data-inventory-tab]") || []) {
      button.addEventListener("click", () => this.selectTab(button.dataset.inventoryTab))
    }
    root?.querySelector("#pilot-inventory-preview")?.addEventListener("click", () => {
      const item = this.entriesForTab().find(item => item.id === this.selectedId)
      if (this.tab === "personal" && item?.previewable) this.onPreview?.(item)
    })
    root?.querySelector("#pilot-inventory-close")?.addEventListener("click", () => this.close())
    root?.querySelector("#pilot-inventory-refresh")?.addEventListener("click",
      () => this.refresh())
  }

  open() {
    if (!this.root || this.opened) return
    this.previousFocus = typeof document !== "undefined" ? document.activeElement : null
    this.opened = true
    this.tab = "personal"
    this.selectedId = null
    this.data = null
    this.syncTabs()
    this.clearContents()
    this.root.style.display = "flex"
    this.onOpen?.()
    this.root.querySelector("#pilot-inventory-close")?.focus({preventScroll: true})
    this.refresh()
  }

  close() {
    if (!this.opened) return
    this.opened = false
    this.seq++
    this.busy = false
    this.root.style.display = "none"
    if (this.previousFocus?.isConnected) {
      this.previousFocus.focus?.({preventScroll: true})
    }
    this.previousFocus = null
  }

  refresh() {
    if (!this.opened || this.busy || typeof this.fetch !== "function") return
    const seq = ++this.seq
    this.busy = true
    this.status("Reading authenticated cargo and equipment…")
    const button = this.root.querySelector("#pilot-inventory-refresh")
    if (button) button.disabled = true
    this.fetch((ok, reply) => {
      if (!this.opened || seq !== this.seq) return
      this.busy = false
      if (button) button.disabled = false
      if (ok && reply && typeof reply === "object") {
        this.data = reply
        this.render()
        this.status("Inventory synchronized · read-only")
      } else {
        this.status("Inventory unavailable: " +
          text(reply?.reason || "link error").replaceAll("_", " "))
      }
    })
  }

  status(message) {
    const label = this.root?.querySelector("#pilot-inventory-message")
    if (label) label.textContent = message
  }

  selectTab(tab) {
    if (!["personal", "cargo", "equipment", "configs"].includes(tab)) return
    this.tab = tab
    this.selectedId = null
    this.syncTabs()
    this.render()
  }

  syncTabs() {
    for (const button of this.root?.querySelectorAll?.("[data-inventory-tab]") || []) {
      button.setAttribute("aria-pressed", String(button.dataset.inventoryTab === this.tab))
    }
    for (const pane of this.root?.querySelectorAll?.("[data-inventory-pane]") || []) {
      pane.hidden = pane.dataset.inventoryPane !== this.tab
    }
  }

  clearContents() {
    for (const id of ["personal", "cargo", "equipment", "configs"]) {
      this.root?.querySelector("#pilot-inventory-" + id)?.replaceChildren()
    }
    this.renderDetails(null)
  }

  entriesForTab(tab = this.tab) {
    if (!this.data) return []
    if (tab === "personal") return (this.data.personal?.entries || []).filter(item => Number.isInteger(item.quantity) && item.quantity > 0)
    if (tab === "cargo") return cargoRows(this.data).map(item => ({...item, category: "cargo"}))
    if (tab === "equipment") {
      const categories = new Map((this.data.catalog || []).map(item => [item.id, item.category]))
      return equipmentRows(this.data).map(item => ({...item, category: item.category || categories.get(item.id) || "equipment"}))
    }
    return []
  }

  renderDetails(item) {
    const details = this.root?.querySelector("#pilot-inventory-details")
    if (!details) return
    const write = (id, value) => {
      const node = this.root.querySelector("#pilot-inventory-item-" + id)
      if (node) node.textContent = value
    }
    write("glyph", item ? glyph(item.category) : "◇")
    write("name", item ? item.name : "Select an item")
    write("category", item ? text(item.category || "item").replaceAll("_", " ") : "Inspect your inventory")
    write("quantity", item ? "Quantity: " + item.quantity : "")
    const condition = inventoryCondition(item?.condition)
    write("condition", condition ? "Condition: " + condition : "")
    write("mass", item?.mass_g != null ? "Stack mass: " + (item.mass_g * item.quantity / 1000).toFixed(2) + " kg" :
      item?.total_tonnes != null ? "Stack mass: " + item.total_tonnes + " t" : "")
    write("volume", item?.volume_ml != null ? "Stack volume: " + (item.volume_ml * item.quantity / 1000).toFixed(2) + " L" : "")
    write("slot", item?.slot ? "Equipped: " + text(item.slot).replaceAll("_", " ") : "")
    const preview = this.root.querySelector("#pilot-inventory-preview")
    if (preview) preview.hidden = !(this.tab === "personal" && item?.previewable && this.onPreview)
  }

  selectItem(item) {
    this.selectedId = item?.id ?? null
    for (const button of this.root?.querySelectorAll?.("[data-inventory-item]") || []) {
      button.setAttribute("aria-pressed", String(button.dataset.inventoryItem === text(this.selectedId)))
    }
    this.renderDetails(item)
  }

  renderGrid(tab) {
    const list = this.root.querySelector("#pilot-inventory-" + tab)
    if (!list) return
    const entries = this.entriesForTab(tab)
    const cells = inventoryCells(entries).map(item => {
      const li = document.createElement("li")
      li.className = "mmo-inventory-cell"
      if (!item) {
        li.classList.add("mmo-inventory-empty")
        li.setAttribute("aria-hidden", "true")
        return li
      }
      const button = document.createElement("button")
      button.type = "button"
      button.className = "mmo-inventory-item"
      button.dataset.inventoryItem = text(item.id)
      button.setAttribute("aria-pressed", String(tab === this.tab && item.id === this.selectedId))
      button.setAttribute("aria-label", item.name + ", quantity " + item.quantity)
      button.title = item.name + " · x" + item.quantity
      const icon = document.createElement("span")
      icon.className = "mmo-inventory-glyph"
      icon.setAttribute("aria-hidden", "true")
      icon.textContent = glyph(item.category)
      const count = document.createElement("span")
      count.className = "mmo-inventory-count"
      count.textContent = text(item.quantity)
      const label = document.createElement("span")
      label.className = "mmo-inventory-name"
      label.textContent = item.name
      button.append(icon, count, label)
      if (item.slot) {
        const equipped = document.createElement("span")
        equipped.className = "mmo-inventory-equipped"
        equipped.textContent = "E"
        button.append(equipped)
      }
      button.addEventListener("click", () => this.selectItem(item))
      li.append(button)
      return li
    })
    list.replaceChildren(...cells)
    if (tab === this.tab) {
      const count = this.root.querySelector("#pilot-inventory-stack-count")
      if (count) count.textContent = entries.length + (entries.length === 1 ? " stack" : " stacks")
      this.selectItem(entries.find(item => item.id === this.selectedId) || null)
    }
  }

  render() {
    if (!this.data || !this.root) return
    const view = this.data
    const target = selector => this.root.querySelector(selector)
    const write = (selector, value) => {
      const node = target(selector)
      if (node) node.textContent = text(value)
    }
    write("#pilot-inventory-ship", view.ship?.name || "Active ship")
    write("#pilot-inventory-credits", creditLabel(view.credits))
    write("#pilot-inventory-capacity",
      (view.cargo?.used_tonnes || 0) + " / " +
      (view.cargo?.capacity_tonnes || 0) + " t")
    write("#pilot-inventory-active", "Configuration " + view.active_configuration)

    for (const tab of ["personal", "cargo", "equipment"]) this.renderGrid(tab)
    const details = target("#pilot-inventory-details")
    if (details) details.hidden = this.tab === "configs"
    const count = target("#pilot-inventory-stack-count")
    if (count && this.tab === "configs") count.textContent = ""
    const configs = target("#pilot-inventory-configs")
    if (configs) {
      const elements = (view.configurations || []).map(config => {
        const section = document.createElement("section")
        section.className = "rounded-xl border border-slate-700/70 bg-slate-900/65 p-3"
        const title = document.createElement("h4")
        title.className = "text-sm font-bold text-cyan-200"
        title.textContent = "Config " + config.number +
          (config.active ? " · ACTIVE" : " · SAVED")
        section.appendChild(title)
        const ul = document.createElement("ul")
        ul.className = "mt-2 grid gap-1 text-xs"
        ul.replaceChildren(...installedRows(config, view.catalog, view.ship).map(row))
        section.appendChild(ul)
        return section
      })
      configs.replaceChildren(...elements)
    }
  }
}
