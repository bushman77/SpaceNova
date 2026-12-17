import test from "node:test"
import assert from "node:assert/strict"
import {inventoryIcon,renderInventoryIcon,inventoryCharge} from "./inventory_item_icons.mjs"
test("all seventeen starter items use unique original artwork",()=>{
  const ids=["branch","granite","iron_ore","plant_fibre","copper_wire","salvaged_energy_cell","scrap_metal","polymer_scrap","basic_polymer","basic_power_pack","basic_cutter","fibre_wraps","improvised_boots","scrap_vest","utility_sling","basic_research_bench","construction_projector"]
  const urls=ids.map(id=>inventoryIcon({id:"instance",item_id:id}))
  assert.equal(new Set(urls).size,ids.length)
  for(const url of urls)assert.match(url,/^data:image\/svg\+xml,/)
  assert.equal(inventoryIcon({id:"granite"}),inventoryIcon({item_id:"granite"}))
  assert.equal(inventoryIcon({item_id:"__proto__"}),null)
  assert.equal(inventoryIcon({id:"unknown"}),null)
  assert.equal(inventoryIcon(null),null)
})
test("known artwork has accessible decoration and an unknown item falls back",()=>{
  const node={textContent:"",ownerDocument:{createElement:()=>({})},replaceChildren(img){this.img=img;img.parentNode=this}}
  renderInventoryIcon(node,{item_id:"basic_cutter"},"⚒")
  assert.equal(node.img.alt,"")
  assert.equal(node.img.draggable,false)
  assert.ok(node.img.src.startsWith("data:image/"))
  node.img.onerror()
  assert.equal(node.textContent,"⚒")
  renderInventoryIcon(node,{item_id:"unknown"},"◆")
  assert.equal(node.textContent,"◆")
})

test("charge bars follow individual power packs and do not treat unknown charge as depleted",()=>{
  const pack={item_id:"basic_power_pack",capacity_j:60000,condition:10000}
  const full={...pack,charge_j:60000},partial={...pack,charge_j:12000},empty={...pack,charge_j:0}
  assert.deepEqual(inventoryCharge(empty),{charge:0,capacity:60000,percent:0,depleted:true,label:"0%"})
  assert.equal(inventoryCharge(full).label,"100%")
  assert.equal(inventoryCharge(partial).label,"20%")
  assert.equal(inventoryCharge({...pack,charge_j:1}).label,"<1%")
  assert.equal(inventoryCharge(pack),null)
  assert.equal(inventoryCharge({...pack,charge_j:60001}),null)
  assert.equal(inventoryCharge({...empty,item_id:"granite"}),null)
  const icons=[full,partial,empty].map(inventoryIcon)
  assert.equal(new Set(icons).size,3)
  assert.match(decodeURIComponent(icons[2]),/#9c5551/)
  assert.doesNotMatch(decodeURIComponent(icons[2]),/stroke="#7bdbba"/)
  assert.match(decodeURIComponent(icons[0]),/stroke="#7bdbba"/)
  assert.equal(inventoryIcon({...empty,charge_j:60000}),icons[0])
})
