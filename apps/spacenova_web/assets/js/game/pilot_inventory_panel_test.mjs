import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {PilotInventoryPanel, creditLabel, cargoRows, equipmentRows,
  installedRows, inventoryCells, inventoryCondition, personalBag, wearableSlots, heldSlots, heldSlotActions} from "./pilot_inventory_panel.mjs"

const source = name => readFileSync(new URL(name, import.meta.url), "utf8")

test("inventory displays real cargo stacks, loose gear and installed loadouts", () => {
  const view = {
    cargo: {items: [{id: "medical_supplies", name: "Medical supplies",
      quantity: 3, total_tonnes: 3}, {quantity: 0}]},
    equipment: [{id: "beryl", name: "Beryl", quantity: 2}, {quantity: 0}],
    catalog: [{id: "beryl", name: "Beryl", category: "laser"}],
  }
  assert.equal(creditLabel(25000), "25,000 cr")
  assert.equal(cargoRows(view).length, 1)
  assert.equal(equipmentRows(view).length, 1)
  assert.deepEqual(installedRows(
    {slots: {laser: ["beryl"], generator: [null]}}, view.catalog),
  ["Laser 1: Beryl", "Generator 1: Empty"])
  assert.deepEqual(installedRows(
    {slots: {laser: [null], generator: [null]}}, view.catalog,
    {id: 1, base_damage: 10}),
  ["Laser 1: Garnet · 10 damage (built-in)", "Generator 1: Empty"])
})

test("inventory panel never permits mutable operations or reads client IDs", () => {
  const ui = source("./pilot_inventory_panel.mjs")
  const game = source("./client.js")
  const markup = source("../../../lib/spacenova_web/controllers/game_html/show.html.heex")
  const channel = source("../../../lib/spacenova_web/channels/world_channel.ex")
  assert.match(game, /this\.channel\.push\("pilot_inventory", \{\}, 5000\)/)
  assert.match(channel, /World\.pilot_inventory\(socket\.assigns\.world_session_id\)/)
  assert.doesNotMatch(ui, /station_outfitting_purchase|station_outfitting_fit/)
  assert.match(markup, /id="pilot-inventory-panel"/)
  assert.match(markup, /id="pilot-inventory-cargo"/)
  assert.match(markup, /id="pilot-inventory-equipment"/)
  assert.match(markup, /id="pilot-inventory-configs"/)
  assert.match(markup, /id="nav-inventory-open"/)
  assert.match(markup, /id="cockpit-inventory-open"/)
})

test("panel opens without docking, refreshes on demand and ignores closed replies", () => {
  let delivered
  let opens = 0
  const nodes = new Map([
    ["#pilot-inventory-close", {focus() {}, addEventListener() {}}],
    ["#pilot-inventory-refresh", {disabled: false, addEventListener() {}}],
    ["#pilot-inventory-message", {textContent: ""}],
  ])
  const root = {
    style: {display: "none"},
    querySelector(key) { return nodes.get(key) || null },
  }
  const panel = new PilotInventoryPanel({
    root, fetch: done => { delivered = done }, onOpen: () => opens++,
  })
  panel.open()
  assert.equal(panel.opened, true)
  assert.equal(opens, 1)
  assert.equal(root.style.display, "flex")
  assert.equal(nodes.get("#pilot-inventory-refresh").disabled, true)
  panel.close()
  delivered(true, {credits: 999})
  assert.equal(panel.data, null)
  assert.equal(root.style.display, "none")
  assert.equal(panel.busy, false)
})

test("MMO inventory keeps distinct stacks and grows beyond the visual minimum", () => {
  const a = {id:"a", quantity:1}, b = {id:"b", quantity:12}
  assert.equal(inventoryCells([]).length, 30)
  assert.deepEqual(inventoryCells([a,b,{id:"zero",quantity:0}]).slice(0,3), [a,b,null])
  const full = Array.from({length:31}, (_,i)=>({id:String(i),quantity:1}))
  assert.equal(inventoryCells(full).length,36)
  assert.equal(inventoryCells(full)[30].id,"30")
  assert.equal(inventoryCondition(10000),"100%")
  assert.equal(inventoryCondition(8750),"87.5%")
  assert.equal(inventoryCondition(null),null)
  const markup = source("../../../lib/spacenova_web/controllers/game_html/show.html.heex")
  for (const tab of ["personal","cargo","equipment","configs"]) {
    assert.match(markup,new RegExp('data-inventory-tab="'+tab+'"'))
    assert.match(markup,new RegExp('data-inventory-pane="'+tab+'"'))
  }
  assert.match(markup,/id="pilot-inventory-preview"/)
})

test("wearable slots reflect server equipment without duplicating it in backpack", () => {
  const suit = {id:"suit",quantity:1,slot:"body"}
  const ore = {id:"ore",quantity:8,slot:null}
  const custom = {id:"utility",quantity:1,slot:"life_support"}
  const owned = [suit,ore,custom]
  assert.deepEqual(personalBag(owned),[ore])
  const slots = wearableSlots(owned)
  assert.equal(slots.find(s=>s.id==="body").item,suit)
  assert.equal(slots.find(s=>s.id==="head").item,null)
  assert.equal(slots.find(s=>s.id==="life_support").item,custom)
  assert.equal(wearableSlots([]).filter(s=>s.item).length,0)
  assert.equal(wearableSlots([{id:"unworn",quantity:1,wearable_slot:"body"}]).find(s=>s.id==="body").item,null)
  const markup = source("../../../lib/spacenova_web/controllers/game_html/show.html.heex")
  assert.match(markup,/id="pilot-wearable-left"/)
  assert.match(markup,/id="pilot-wearable-right"/)
  assert.match(markup,/class="pilot-paper-doll"/)
})

test("held slots are separate from armour and use explicit server-approved choices",()=>{
  const cutter={id:"c",quantity:1,category:"tool",held_slots:["primary","secondary"],slot:null}
  const other={id:"o",quantity:1,slot:"secondary"}
  const fibre={id:"f",quantity:2,category:"material"}
  assert.deepEqual(heldSlots([cutter,other]).map(s=>[s.id,s.item?.id??null]),[["primary",null],["secondary","o"]])
  assert.deepEqual(heldSlotActions(cutter,[cutter,other]).map(s=>[s.id,s.occupied]),[["primary",false],["secondary",true]])
  assert.deepEqual(heldSlotActions(fibre,[fibre]),[])
  const equipped={...cutter,slot:"primary"}
  assert.deepEqual(personalBag([equipped,other,fibre]),[fibre])
  assert.equal(wearableSlots([equipped,other]).some(s=>s.id==="primary"||s.id==="secondary"),false)
  assert.deepEqual(heldSlotActions(equipped,[equipped]).map(s=>[s.id,s.label]),[["secondary","Move to Secondary"]])
  const markup=source("../../../lib/spacenova_web/controllers/game_html/show.html.heex")
  assert.match(markup,/id="pilot-held-slots"/)
  assert.match(markup,/id="pilot-held-actions"/)
})
