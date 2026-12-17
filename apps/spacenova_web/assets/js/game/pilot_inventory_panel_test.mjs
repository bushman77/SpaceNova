import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {PilotInventoryPanel, groupCraftingRecipes, creditLabel, cargoRows, equipmentRows,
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
  for (const tab of ["personal","crafting","cargo","equipment","configs"]) {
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

test("depleted and charged packs have distinct names, charge badges and wear details",()=>{
  const nodes=new Map()
  const doc={createElement:tag=>{
    const node={tag,ownerDocument:doc,children:[],dataset:{},attributes:{},className:"",
      textContent:"",addEventListener(){},setAttribute(key,value){this.attributes[key]=value},
      append(...children){this.children.push(...children)},
      replaceChildren(...children){this.children=children}}
    node.classList={add(name){node.className+=" "+name}}
    return node
  }}
  for(const id of ["#pilot-inventory-personal","#pilot-wearable-left","#pilot-wearable-right",
    "#pilot-inventory-details","#pilot-inventory-item-name","#pilot-inventory-item-charge",
    "#pilot-inventory-item-condition","#pilot-inventory-item-glyph"])nodes.set(id,doc.createElement("div"))
  const root={querySelector:id=>nodes.get(id)||null}
  const panel=new PilotInventoryPanel({root})
  panel.tab="personal"
  panel.selectItem=()=>{}
  const pack={quantity:1,category:"equipment",item_id:"basic_power_pack",condition:10000,capacity_j:60000}
  const empty={...pack,id:"used",name:"Depleted Basic Power Pack",charge_j:0,slot:null}
  const fresh={...pack,id:"fresh",name:"Basic Power Pack",charge_j:60000,slot:null}
  const previousDocument=globalThis.document
  globalThis.document=doc
  try{
    panel.data={personal:{entries:[empty,fresh]}}
    panel.renderGrid("personal")
    const [usedButton,freshButton]=nodes.get("#pilot-inventory-personal").children.slice(0,2).map(cell=>cell.children[0])
    assert.equal(usedButton.children[2].textContent,"Depleted Basic Power Pack")
    assert.equal(usedButton.children[3].textContent,"0%")
    assert.match(usedButton.children[3].className,/is-depleted/)
    assert.equal(freshButton.children[3].textContent,"100%")
    assert.match(usedButton.title,/Charge 0%/)
    panel.data={personal:{entries:[{...empty,slot:"power_pack"},fresh]}}
    panel.renderWearables()
    const slot=nodes.get("#pilot-wearable-right").children.find(button=>button.dataset.wearableSlot==="power_pack")
    assert.match(slot.children[1].textContent,/0%/)
    assert.equal(slot.children[2].textContent,"Depleted Basic Power Pack")
    panel.renderDetails(empty)
    assert.equal(nodes.get("#pilot-inventory-item-name").textContent,"Depleted Basic Power Pack")
    assert.match(nodes.get("#pilot-inventory-item-charge").textContent,/Charge: 0%/)
    assert.equal(nodes.get("#pilot-inventory-item-condition").textContent,"Condition: 100%")
    panel.renderDetails({...empty,name:"Basic Power Pack",charge_j:60000})
    assert.equal(nodes.get("#pilot-inventory-item-name").textContent,"Basic Power Pack")
    assert.match(nodes.get("#pilot-inventory-item-charge").textContent,/Charge: 100%/)
    panel.renderDetails(null)
    assert.equal(nodes.get("#pilot-inventory-item-charge").textContent,"")
  }finally{
    if(previousDocument===undefined)delete globalThis.document
    else globalThis.document=previousDocument
  }
})


test("crafting has a dedicated top-level pane and merge stacks stays in the backpack", () => {
  const markup=source("../../../lib/spacenova_web/controllers/game_html/show.html.heex")
  assert.match(markup,/data-inventory-tab="personal"[^>]*>Personal<\/button>\s*<button[^>]*data-inventory-tab="crafting"[^>]*>Crafting<\/button>/)
  const personal=markup.slice(markup.indexOf('data-inventory-pane="personal"'),markup.indexOf('id="pilot-personal-crafting"'))
  assert.match(personal,/id="pilot-inventory-compact"/)
  assert.doesNotMatch(personal,/id="pilot-craft-recipes"/)
  assert.match(markup,/id="pilot-personal-crafting" data-inventory-pane="crafting"/)
})

test("crafting hides equipment details, preserves authenticated recipe state and retries safely", () => {
  const nodes=new Map()
  const doc={createElement:tag=>({tag,children:[],dataset:{},textContent:"",hidden:false,
    addEventListener(event,fn){this[event]=fn},
    setAttribute(key,value){this[key]=value},
    append(...children){this.children.push(...children)},
    replaceChildren(...children){this.children=children},
    focus(){},
  })}
  for(const id of ["#pilot-inventory-title","#pilot-inventory-details","#pilot-inventory-message",
    "#pilot-personal-crafting","#pilot-craft-recipes","#pilot-craft-categories","#pilot-craft-unavailable","#pilot-inventory-compact",
    "#pilot-inventory-stack-count",".mmo-inventory-window"])nodes.set(id,doc.createElement("div"))
  const panes=["personal","crafting","cargo"].map(tab=>({dataset:{inventoryPane:tab},hidden:false}))
  const tabs=["personal","crafting","cargo"].map(tab=>({...doc.createElement("button"),dataset:{inventoryTab:tab}}))
  const root={style:{},querySelector:id=>nodes.get(id)||null,
    querySelectorAll:selector=>selector==="[data-inventory-pane]"?panes:selector==="[data-inventory-tab]"?tabs:[]}
  const sent=[]
  let nextFetch
  const panel=new PilotInventoryPanel({root,fetch:done=>{nextFetch=done},
    mutate:(event,payload,done)=>{sent.push({event,payload,done})}})
  const previousDocument=globalThis.document
  globalThis.document=doc
  try{
    panel.open("crafting")
    assert.equal(panel.tab,"crafting")
    assert.equal(nodes.get("#pilot-inventory-title").textContent,"Crafting")
    assert.equal(nodes.get("#pilot-inventory-details").hidden,true)
    assert.deepEqual(panes.map(p=>p.hidden),[true,false,true])
    const reply={personal:{entries:[{id:"f",item_id:"plant_fibre",quantity:5,condition:10000}],
      crafting:{enabled:true,recipes:[{id:"ready",name:"Ready",group:"materials",inputs:[{item_id:"plant_fibre",name:"Plant fibre",quantity:2}]},
        {id:"missing",name:"Missing",group:"tools",inputs:[{item_id:"granite",name:"Granite",quantity:3}]}]}}}
    nextFetch(true,reply)
    const list=nodes.get("#pilot-craft-recipes")
    const categories=nodes.get("#pilot-craft-categories")
    const cards=()=>list.children.flatMap(section=>section.children.at(-1).children)
    const category=id=>categories.children.find(button=>button.dataset.craftGroup===id)
    assert.equal(list.children.length,2)
    assert.deepEqual(list.children.map(section=>section.dataset.craftSection),["materials","tools"])
    assert.equal(category("all")["aria-pressed"],"true")
    category("tools").click()
    assert.equal(category("tools")["aria-pressed"],"true")
    assert.equal(cards().length,1)
    assert.equal(cards()[0].children[0].textContent,"Missing")
    category("materials").click()
    assert.equal(cards().length,1)
    category("all").click()
    assert.equal(cards()[0].children[1].textContent,"Plant fibre 5/2")
    assert.equal(cards()[0].children[2].disabled,false)
    assert.equal(cards()[1].children[2].disabled,true)
    cards()[0].children[2].click()
    assert.equal(sent[0].event,"personal_craft")
    assert.equal(sent[0].payload.recipe_id,"ready")
    assert.equal(cards()[0].children[2].disabled,true)
    sent[0].done(false,{reason:"timeout"})
    category("tools").click()
    assert.equal(cards()[0].children[0].textContent,"Missing")
    category("materials").click()
    assert.equal(cards()[0].children[2].textContent,"Retry craft")
    cards()[0].children[2].click()
    assert.equal(sent[1].payload.request_key,sent[0].payload.request_key)
    sent[1].done(true,{})
    nextFetch(true,reply)
    assert.equal(cards()[0].children[2].textContent,"Craft")
    assert.equal(category("materials")["aria-pressed"],"true")
    nodes.get(".mmo-inventory-window").scrollTop=100
    panel.selectTab("personal")
    assert.equal(nodes.get(".mmo-inventory-window").scrollTop,0)
    assert.equal(nodes.get("#pilot-inventory-details").hidden,false)
    assert.equal(list.children.length,0)
    assert.equal(nodes.get("#pilot-inventory-compact").hidden,false)
    panel.selectTab("crafting")
    assert.equal(nodes.get("#pilot-inventory-details").hidden,true)
    assert.equal(list.children.length,1)
    assert.equal(category("materials")["aria-pressed"],"true")
    panel.data={personal:{crafting:{enabled:true,recipes:[reply.personal.crafting.recipes[1]]},entries:[]}}
    panel.render()
    assert.equal(category("all")["aria-pressed"],"true")
    assert.equal(cards()[0].children[0].textContent,"Missing")
    panel.data={personal:{crafting:{enabled:false},entries:[]}}
    panel.render()
    assert.equal(list.children.length,0)
    assert.equal(nodes.get("#pilot-craft-unavailable").hidden,false)
    assert.equal(categories.hidden,true)
    assert.equal(nodes.get("#pilot-inventory-compact").hidden,true)
  }finally{
    if(previousDocument===undefined)delete globalThis.document
    else globalThis.document=previousDocument
  }
})


test("recipe groups remain ordered and never drop unfamiliar or older recipe metadata",()=>{
  const recipes=[{id:"claim",group:"field_equipment"},{id:"polymer",group:"materials"},
    {id:"unknown",group:"future"},{id:"legacy"},{id:"pack",group:"power"},{id:"cutter",group:"tools"}]
  assert.deepEqual(groupCraftingRecipes(recipes).map(group=>[group.id,group.recipes.map(recipe=>recipe.id)]),
    [["materials",["polymer"]],["tools",["cutter"]],["power",["pack"]],
      ["field_equipment",["claim"]],["other",["unknown","legacy"]]])
  assert.deepEqual(groupCraftingRecipes([]),[])
})
