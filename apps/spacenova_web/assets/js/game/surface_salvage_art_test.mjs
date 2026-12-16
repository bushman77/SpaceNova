import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {isSalvage,createSalvageArt,createSalvageMesh} from "./surface_salvage_art.mjs"

const kinds=["scrap_metal","polymer_scrap","copper_wire","salvaged_energy_cell"]
const create=(item_id,art,id=item_id)=>createSalvageMesh({id,item_id,quantity:item_id==="salvaged_energy_cell"?1:2},art)
function meshes(root){
  const result=[]
  root.traverse(o=>{if(o.isMesh)result.push(o)})
  return result
}
test("salvage is distinct detailed local geometry, without a placeholder or glowing beacon",()=>{
  const art=createSalvageArt()
  const expected=["open_steel_pipe","shattered_polymer_housing","stripped_copper_end","positive_terminal"]
  for(const [index,kind] of kinds.entries()){
    const root=create(kind,art)
    const all=meshes(root)
    assert.equal(root.userData.salvageKind,kind)
    assert.ok(all.some(m=>m.name===expected[index]))
    assert.ok(all.length>=9)
    let triangles=0
    for(const m of all){
      const geometry=m.geometry
      assert.ok(geometry.attributes.position.array.every(Number.isFinite))
      assert.ok(geometry.attributes.normal.array.every(Number.isFinite))
      triangles+=(geometry.index?.count??geometry.attributes.position.count)/3
      assert.equal(m.material.emissive.getHex(),0)
      assert.ok(m.material.roughness>=.46)
    }
    assert.ok(triangles<12000,"bounded triangle count: "+kind+" "+triangles)
    const b=new THREE.Box3().setFromObject(root)
    const dim=b.getSize(new THREE.Vector3())
    assert.ok(b.min.y>=-.000001&&b.min.y<.02,"rests at ground: "+kind+" "+b.min.y)
    assert.ok(dim.x<1.2&&dim.z<1.2&&dim.y<.6)
    assert.ok(dim.x>.15&&dim.z>.15&&dim.y>.035)
  }
  assert.equal(isSalvage("plant_fibre"),false)
  assert.equal(createSalvageMesh({id:"rock",item_id:"granite"},art),null)
  art.dispose()
})

test("weathering is deterministic, non-uniform and shared, and variation is stable per node",()=>{
  const art=createSalvageArt(),other=createSalvageArt()
  for(const name of ["steel","polymer","cell"]){
    assert.deepEqual(art[name].image.data,other[name].image.data)
    assert.ok(new Set(art[name].image.data).size>25)
    assert.equal(art[name].colorSpace,THREE.SRGBColorSpace)
  }
  const first=create("scrap_metal",art,"same"),second=create("scrap_metal",art,"same"),different=create("scrap_metal",art,"other")
  const signature=root=>meshes(root).map(m=>[m.name,m.geometry.attributes.position.array,m.position.toArray(),m.parent.rotation.toArray()])
  assert.deepEqual(signature(first),signature(second))
  assert.notDeepEqual(signature(first),signature(different))
  assert.ok(meshes(first).some(m=>m.material.map===art.steel))
  let disposed=0
  for(const name of ["steel","polymer","cell"])art[name].addEventListener("dispose",()=>disposed++)
  art.dispose();other.dispose()
  assert.equal(disposed,3)
})
