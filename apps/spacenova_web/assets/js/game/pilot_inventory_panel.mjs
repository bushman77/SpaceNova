import {renderInventoryIcon,inventoryCharge} from "./inventory_item_icons.mjs"
import {renderTechnology,renderSkills} from "./pilot_progression.mjs"
// The server owns inventory and equipment state. Mutations request a slot
// for an owned instance and render only the acknowledged inventory snapshot.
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

// Presentation only. The existing catalog's "body" is a distinct slot;
// do not infer a chest/body alias or multi-slot suit behavior.
export const WEARABLE_SLOTS = [
  {id:"head", label:"Head", side:"left", glyph:"◉"},
  {id:"body", label:"Body / suit", side:"left", glyph:"⬡"},
  {id:"hands", label:"Hands", side:"left", glyph:"✋"},
  {id:"legs", label:"Legs", side:"left", glyph:"Ⅱ"},
  {id:"feet", label:"Feet", side:"left", glyph:"▰"},
  {id:"back", label:"Back", side:"right", glyph:"▣"},
  {id:"shield", label:"Shield", side:"right", glyph:"◇"},
  {id:"power_pack", label:"Power pack", side:"right", glyph:"ϟ"},
]
export const HELD_SLOTS = [
  {id:"primary",label:"Primary",key:"1",glyph:"⚒"},
  {id:"secondary",label:"Secondary",key:"2",glyph:"⚒"},
]
export function heldSlots(entries = []) {
  return HELD_SLOTS.map(slot=>({...slot,item:entries.find(item=>item?.slot===slot.id && item.quantity===1)||null}))
}
export function heldSlotActions(item,entries=[]) {
  if(!item || item.quantity!==1 || !Array.isArray(item.held_slots))return []
  return heldSlots(entries).filter(slot=>item.held_slots.includes(slot.id)&&item.slot!==slot.id)
    .map(slot=>({...slot,occupied:!!slot.item,label:(item.slot?"Move to ":"Equip ")+slot.label}))
}
export function personalBag(entries = []) {
  return entries.filter(item => item && !item.slot && Number.isInteger(item.quantity) && item.quantity > 0)
}
export function wearableSlots(entries = []) {
  const worn = entries.filter(item => item && typeof item.slot === "string" &&
    item.slot.length && Number.isInteger(item.quantity) && item.quantity > 0)
  const slots = WEARABLE_SLOTS.map(slot => ({...slot, item: worn.find(item => item.slot === slot.id) || null}))
  // Never hide a legitimate server-defined slot that this UI doesn't know.
  for (const item of worn) {
    if (!HELD_SLOTS.some(slot => slot.id === item.slot) && !slots.some(slot => slot.id === item.slot)) {
      slots.push({id:item.slot, label:item.slot.replaceAll("_"," "), side:"right", glyph:"◇", item})
    }
  }
  return slots
}

// Server-provided recipe group IDs are distinct from inventory item categories.
// Unknown/missing groups remain visible, including during mixed-version updates.
export const CRAFT_GROUPS = [
  {id:"materials",label:"Materials"},
  {id:"tools",label:"Tools"},
  {id:"power",label:"Power"},
  {id:"wearables",label:"Clothing & Gear"},
  {id:"field_equipment",label:"Field Equipment"},
  {id:"other",label:"Other"},
]
export function groupCraftingRecipes(recipes = []) {
  const groups = CRAFT_GROUPS.map(group=>({...group,recipes:[]}))
  const byId = new Map(groups.map(group=>[group.id,group]))
  for (const recipe of recipes) (byId.get(recipe.group)||byId.get("other")).recipes.push(recipe)
  return groups.filter(group=>group.recipes.length)
}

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
  constructor({root, fetch, mutate, onOpen, onPreview, onConstruction, activeHeldSlot} = {}) {
    this.root = root
    this.fetch = fetch
    this.mutate = mutate
    this.mutating = false
    this.pendingCraft = new Map()
    this.craftGroup = "all"
    this.onOpen = onOpen
    this.onPreview = onPreview
    this.onConstruction = onConstruction
    this.activeHeldSlot = activeHeldSlot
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
    root?.querySelector("#pilot-inventory-compact")?.addEventListener("click", () => this.change("personal_compact", {}))
    root?.querySelector("#pilot-inventory-slot-action")?.addEventListener("click", () => {
      const item = this.entriesForTab().find(item => item.id === this.selectedId)
      if (this.tab === "personal" && (item?.wearable_slot || item?.slot)) {
        this.change("personal_slot", {entry_id: item.id, action: item.slot ? "unequip" : "equip"})
      }
    })
    root?.querySelector("#pilot-inventory-close")?.addEventListener("click", () => this.close())
    root?.querySelector("#pilot-inventory-refresh")?.addEventListener("click",
      () => this.refresh())
  }

  open(tab="personal") {
    if (!this.root || this.opened) return
    this.previousFocus = typeof document !== "undefined" ? document.activeElement : null
    this.opened = true
    this.tab = ["crafting","technology","skills"].includes(tab)?tab:"personal"
    this.selectedTechnology = null
    this.selectedId = null
    this.data = null
    this.syncTabs()
    this.clearContents()
    this.root.style.display = "flex"
    this.resetScroll()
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
    this.progressionCleanup?.()
    this.progressionCleanup=null
    if (this.previousFocus?.isConnected) {
      this.previousFocus.focus?.({preventScroll: true})
    }
    this.previousFocus = null
  }

  refresh() {
    if (!this.opened || this.busy || this.mutating || typeof this.fetch !== "function") return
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
        this.status("Inventory synchronized")
      } else {
        this.status("Inventory unavailable: " +
          text(reply?.reason || "link error").replaceAll("_", " "))
      }
    })
  }

  change(event, payload) {
    if (!this.opened || this.busy || this.mutating || !this.data?.personal?.crafting?.enabled ||
        typeof this.mutate !== "function") return
    this.mutating = true
    if(event==="starter_research")this.render()
    this.renderCrafting()
    this.renderDetails(this.entriesForTab().find(item=>item.id===this.selectedId))
    this.status("Processing…")
    this.mutate(event, payload, (ok, reply) => {
      this.mutating = false
      if (event === "personal_craft" && (ok || !["timeout", "sector_link_unavailable"].includes(reply?.reason))) {
        this.pendingCraft.delete(payload.recipe_id)
      }
      if (!this.opened) return
      if (ok) this.refresh()
      else {
        if(event==="starter_research")this.render()
        this.renderCrafting()
        this.renderDetails(this.entriesForTab().find(item=>item.id===this.selectedId))
        this.status("Action unavailable: " + text(reply?.reason || "link error").replaceAll("_", " "))
      }
    })
  }

  renderCrafting() {
    const area = this.root?.querySelector("#pilot-personal-crafting")
    if (!area) return
    const crafting = this.data?.personal?.crafting
    const list = this.root.querySelector("#pilot-craft-recipes")
    const categories = this.root.querySelector("#pilot-craft-categories")
    const compact = this.root.querySelector("#pilot-inventory-compact")
    if (compact) {
      compact.hidden = !crafting?.enabled
      compact.disabled = !crafting?.enabled || this.mutating || this.busy
    }
    const recipes = crafting?.recipes || []
    const unavailable = this.root.querySelector("#pilot-craft-unavailable")
    if (unavailable) {
      unavailable.hidden = !this.data || (!!crafting?.enabled && recipes.length > 0)
      unavailable.textContent = crafting?.enabled ? "No recipes available." : "Personal crafting is unavailable here."
    }
    if (!list) return
    if (!crafting?.enabled || this.tab !== "crafting" || !recipes.length) {
      list.replaceChildren()
      if (categories) {
        categories.hidden = true
        categories.replaceChildren()
      }
      return
    }
    const groups = groupCraftingRecipes(recipes)
    if (this.craftGroup !== "all" && !groups.some(group=>group.id===this.craftGroup)) this.craftGroup = "all"
    if (categories) {
      categories.hidden = false
      categories.replaceChildren(...[{id:"all",label:"All",recipes},...groups].map(group=>{
        const button = document.createElement("button")
        button.type = "button"
        button.className = "pilot-craft-category"
        button.dataset.craftGroup = group.id
        button.setAttribute("aria-pressed",String(group.id===this.craftGroup))
        button.textContent = group.label + " (" + group.recipes.length + ")"
        button.addEventListener("click",()=>{
          this.craftGroup = group.id
          this.renderCrafting()
          this.resetScroll()
          categories.querySelector?.('[data-craft-group="'+group.id+'"]')?.focus({preventScroll:true})
        })
        return button
      }))
    }
    const held = new Map()
    for (const item of personalBag(this.data.personal.entries)) {
      if (item.condition > 0) held.set(item.item_id, (held.get(item.item_id) || 0) + item.quantity)
    }
    const recipeCard = recipe => {
      const card = document.createElement("div")
      card.className = "pilot-craft-card"
      const name = document.createElement("strong")
      name.textContent = recipe.name
      const requirements = document.createElement("p")
      requirements.className = "pilot-craft-requirements"
      requirements.textContent = recipe.inputs.map(input =>
        input.name + " " + (held.get(input.item_id) || 0) + "/" + input.quantity).join(" · ")
      const button = document.createElement("button")
      button.type = "button"
      button.className = "nav-button text-xs"
      button.textContent = this.pendingCraft.has(recipe.id) ? "Retry craft" : "Craft"
      button.disabled = this.mutating || this.busy || (!this.pendingCraft.has(recipe.id) &&
        !recipe.inputs.every(input => (held.get(input.item_id) || 0) >= input.quantity))
      button.addEventListener("click", () => {
        if (this.busy || this.mutating) return
        let key = this.pendingCraft.get(recipe.id)
        if (!key) {
          key = Array.from(globalThis.crypto.getRandomValues(new Uint8Array(16)),
            byte => byte.toString(16).padStart(2, "0")).join("")
          this.pendingCraft.set(recipe.id, key)
        }
        this.change("personal_craft", {recipe_id: recipe.id, request_key: key})
      })
      card.append(name, requirements, button)
      return card
    }
    const visible = this.craftGroup==="all"?groups:groups.filter(group=>group.id===this.craftGroup)
    list.replaceChildren(...visible.map(group=>{
      const section = document.createElement("section")
      section.className = "pilot-craft-section"
      section.dataset.craftSection = group.id
      section.setAttribute("aria-label",group.label)
      if (this.craftGroup==="all") {
        const heading = document.createElement("h3")
        heading.textContent=group.label
        section.append(heading)
      }
      const grid = document.createElement("div")
      grid.className = "pilot-crafting-recipes"
      grid.replaceChildren(...group.recipes.map(recipeCard))
      section.append(grid)
      return section
    }))
  }

  status(message) {
    const label = this.root?.querySelector("#pilot-inventory-message")
    if (label) label.textContent = message
  }

  selectTab(tab) {
    if (!["personal", "crafting", "cargo", "equipment", "configs", "technology", "skills"].includes(tab)) return
    this.tab = tab
    this.selectedId = null
    this.syncTabs()
    this.render()
    this.resetScroll()
  }

  resetScroll() {
    const window = this.root?.querySelector(".mmo-inventory-window")
    if (window) window.scrollTop = 0
  }

  syncTabs() {
    const progression=["technology","skills"].includes(this.tab)
    const title=this.root?.querySelector("#pilot-inventory-title")
    if(title)title.textContent=progression?"Pilot progression":this.tab==="crafting"?"Crafting":"Inventory"
    const details=this.root?.querySelector("#pilot-inventory-details")
    if(details)details.hidden=progression||["crafting","configs"].includes(this.tab)
    for (const button of this.root?.querySelectorAll?.("[data-inventory-tab]") || []) {
      button.setAttribute("aria-pressed", String(button.dataset.inventoryTab === this.tab))
    }
    for (const pane of this.root?.querySelectorAll?.("[data-inventory-pane]") || []) {
      pane.hidden = pane.dataset.inventoryPane !== this.tab
    }
  }

  clearContents() {
    this.progressionCleanup?.()
    this.progressionCleanup=null
    for (const id of ["personal", "cargo", "equipment", "configs", "technology", "skills"]) {
      this.root?.querySelector("#pilot-inventory-" + id)?.replaceChildren()
    }
    for (const side of ["left","right"]) this.root?.querySelector("#pilot-wearable-" + side)?.replaceChildren()
    this.root?.querySelector("#pilot-held-slots")?.replaceChildren()
    this.renderDetails(null)
    this.renderCrafting()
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
    renderInventoryIcon(this.root.querySelector("#pilot-inventory-item-glyph"), item, item ? glyph(item.category) : "◇")
    write("name", item ? item.name : "Select an item")
    write("category", item ? text(item.category || "item").replaceAll("_", " ") : "Inspect your inventory")
    write("quantity", item ? "Quantity: " + item.quantity : "")
    const condition = inventoryCondition(item?.condition)
    write("condition", condition ? "Condition: " + condition : "")
    const charge=inventoryCharge(item)
    write("charge", charge ? "Charge: "+charge.label+" ("+charge.charge.toLocaleString("en-CA")+" / "+charge.capacity.toLocaleString("en-CA")+" J)" : "")
    write("mass", item?.mass_g != null ? "Stack mass: " + (item.mass_g * item.quantity / 1000).toFixed(2) + " kg" :
      item?.total_tonnes != null ? "Stack mass: " + item.total_tonnes + " t" : "")
    write("volume", item?.volume_ml != null ? "Stack volume: " + (item.volume_ml * item.quantity / 1000).toFixed(2) + " L" : "")
    write("slot", item?.slot ? "Equipped: " + text(item.slot).replaceAll("_", " ") :
      item?.wearable_slot ? "Wearable slot: " + text(item.wearable_slot).replaceAll("_", " ") :
      item?.held_slots?.length ? "Held equipment" : "")
    const preview = this.root.querySelector("#pilot-inventory-preview")
    if (preview) preview.hidden = !(this.tab === "personal" && item?.previewable && this.onPreview)
    const slotAction = this.root.querySelector("#pilot-inventory-slot-action")
    if (slotAction) {
      slotAction.hidden = !(this.tab === "personal" && (item?.wearable_slot || item?.slot) && this.data?.personal?.crafting?.enabled)
      slotAction.disabled = this.mutating || this.busy || (!item?.slot && item?.condition === 0)
      slotAction.textContent = item?.slot ? "Unequip" : "Equip"
    }
    const actions=this.root.querySelector("#pilot-held-actions")
    if(actions){
      const enabled=this.tab==="personal" && this.data?.personal?.crafting?.enabled
      actions.replaceChildren(...(enabled?heldSlotActions(item,this.entriesForTab("personal")):[]).map(slot=>{
        const button=document.createElement("button")
        button.type="button"
        button.className="nav-button w-full text-xs"
        button.textContent=slot.label+" ["+slot.key+"]"
        button.disabled=this.mutating||this.busy||slot.occupied||item.condition===0
        if(slot.occupied)button.title="Slot occupied · unequip its item first"
        button.addEventListener("click",()=>this.change("personal_slot",{entry_id:item.id,action:"equip",slot:slot.id}))
        return button
      }))
      if(enabled&&item?.item_id==="construction_projector"&&item?.slot&&item.condition>0&&this.onConstruction){
        const blueprints=this.data?.progression?.blueprints||[]
        if(!blueprints.length){
          const hint=document.createElement("p");hint.className="text-xs text-slate-400"
          hint.textContent="Research Basic masonry to unlock construction blueprints.";actions.append(hint)
        }
        const sections=new Map()
        for(const design of blueprints){
          const category=design.group||"Construction"
          if(!sections.has(category)){
            const section=document.createElement("details"),title=document.createElement("summary")
            title.textContent=category;title.className="cursor-pointer text-xs text-cyan-200 py-2"
            section.className="w-full";section.open=category==="Foundations"
            section.append(title);sections.set(category,section);actions.append(section)
          }
          const button=document.createElement("button")
          button.type="button";button.className="nav-button w-full text-xs"
          button.textContent="Project "+design.name+" ("+design.granite+" granite)"
          button.disabled=this.busy||this.mutating
          button.addEventListener("click",()=>this.onConstruction(item,design));sections.get(category).append(button)
        }
      }
      actions.hidden=!actions.childElementCount
    }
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
    const all = this.entriesForTab(tab)
    const entries = tab === "personal" ? personalBag(all) : all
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
      const charge=inventoryCharge(item)
      button.setAttribute("aria-label", item.name + ", quantity " + item.quantity + (charge?", charge "+charge.label:""))
      button.title = item.name + " · x" + item.quantity + (charge?" · Charge "+charge.label:"")
      const icon = document.createElement("span")
      icon.className = "mmo-inventory-glyph"
      icon.setAttribute("aria-hidden", "true")
      renderInventoryIcon(icon,item,glyph(item.category))
      const count = document.createElement("span")
      count.className = "mmo-inventory-count"
      count.textContent = text(item.quantity)
      const label = document.createElement("span")
      label.className = "mmo-inventory-name"
      label.textContent = item.name
      button.append(icon, count, label)
      if(charge){
        const badge=document.createElement("span")
        badge.className="mmo-inventory-charge"+(charge.depleted?" is-depleted":charge.percent<=20?" is-low":"")
        badge.textContent=charge.label
        button.append(badge)
      }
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
      this.selectItem(all.find(item => item.id === this.selectedId) || null)
    }
  }

  renderWearables() {
    const slots = wearableSlots(this.entriesForTab("personal"))
    for (const side of ["left","right"]) {
      const list = this.root.querySelector("#pilot-wearable-" + side)
      if (!list) continue
      list.replaceChildren(...slots.filter(slot => slot.side === side).map(slot => {
        const button = document.createElement("button")
        button.type = "button"
        button.className = "pilot-wearable-slot"
        button.dataset.wearableSlot = slot.id
        button.disabled = !slot.item
        const charge=inventoryCharge(slot.item)
        button.title = slot.label + (slot.item ? ": " + slot.item.name : ": empty") + (charge?" · Charge "+charge.label:"")
        const icon = document.createElement("span")
        icon.className = "pilot-wearable-slot-icon"
        icon.setAttribute("aria-hidden","true")
        renderInventoryIcon(icon,slot.item,slot.item ? glyph(slot.item.category) : slot.glyph)
        const label = document.createElement("span")
        label.className = "pilot-wearable-slot-label"
        label.textContent = slot.label + (charge?" · "+charge.label:"")
        if(charge?.depleted)label.classList.add("is-depleted")
        const name = document.createElement("span")
        name.className = "pilot-wearable-slot-name"
        name.textContent = slot.item?.name || "Empty"
        button.append(icon,label,name)
        if (slot.item) {
          button.dataset.inventoryItem = text(slot.item.id)
          button.setAttribute("aria-pressed", String(this.tab === "personal" && slot.item.id === this.selectedId))
          button.addEventListener("click", () => this.selectItem(slot.item))
        }
        return button
      }))
    }
    const held=heldSlots(this.entriesForTab("personal"))
    const heldList=this.root.querySelector("#pilot-held-slots")
    if(heldList)heldList.replaceChildren(...held.map(slot=>{
      const button=document.createElement("button")
      button.type="button"
      button.className="pilot-wearable-slot pilot-held-slot"
      button.dataset.heldSlot=slot.id
      button.disabled=!slot.item
      button.dataset.active=String((this.activeHeldSlot?.()||"primary")===slot.id)
      button.title=slot.label+" ["+slot.key+"]"+(slot.item?": "+slot.item.name:": empty")
      const icon=document.createElement("span")
      icon.className="pilot-wearable-slot-icon"
      renderInventoryIcon(icon,slot.item,slot.item?glyph(slot.item.category):slot.glyph)
      const label=document.createElement("span")
      label.className="pilot-wearable-slot-label"
      label.textContent=slot.label+" ["+slot.key+"]"
      const name=document.createElement("span")
      name.className="pilot-wearable-slot-name"
      name.textContent=slot.item?.name||"Empty"
      button.append(icon,label,name)
      if(slot.item){
        button.dataset.inventoryItem=text(slot.item.id)
        button.setAttribute("aria-pressed",String(this.tab==="personal"&&slot.item.id===this.selectedId))
        button.addEventListener("click",()=>this.selectItem(slot.item))
      }
      return button
    }))
    const count = this.root.querySelector("#pilot-wearable-count")
    if (count) count.textContent = [...slots,...held].filter(slot => slot.item).length + " equipped"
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

    this.progressionCleanup?.()
    this.progressionCleanup=null
    if(["technology","skills"].includes(this.tab)){
      const details=target("#pilot-inventory-details"),count=target("#pilot-inventory-stack-count")
      if(details)details.hidden=true
      if(count)count.textContent=""
      if(this.tab==="technology")this.progressionCleanup=renderTechnology(
        target("#pilot-inventory-technology"),view.progression,this.selectedTechnology,id=>{this.selectedTechnology=id},
        (id,stage)=>this.change("starter_research",{technology_id:id,stage}),this.mutating||this.busy)
      else renderSkills(target("#pilot-inventory-skills"),view.progression)
      return
    }
    this.renderCrafting()
    if (this.tab === "crafting") {
      const count = target("#pilot-inventory-stack-count")
      if (count) count.textContent = ""
      return
    }
    this.renderWearables()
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
