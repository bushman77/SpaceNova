import test from "node:test"
import assert from "node:assert/strict"
import {inventoryIcon,renderInventoryIcon} from "./inventory_item_icons.mjs"
test("all fifteen starter items use unique original artwork",()=>{
  const ids=["branch","granite","iron_ore","plant_fibre","copper_wire","salvaged_energy_cell","scrap_metal","polymer_scrap","basic_polymer","basic_power_pack","basic_cutter","fibre_wraps","improvised_boots","scrap_vest","utility_sling"]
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
