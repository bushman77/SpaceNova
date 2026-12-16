import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {createMiningArt,createMineralMesh,mineralImpact,createMiningBeam,updateMiningBeam,
  createMineralBreakup,updateMineralBreakup,BREAKUP_MS} from "./surface_mining_visuals.mjs"
import {createCutterView,updateCutterView} from "./surface_cutter_view.mjs"
import {depositHit} from "./surface_cutter.mjs"

const node={id:"granite",item_id:"granite",method:"cut",x:0,y:0,z:-3,target_height:.7,target_radius:.6}
const pose={x:0,y:0,z:0,yaw:0,pitch:-.35}

test("weathered mineral mesh is finite, detailed, buried at its anchor and has shared texture maps",()=>{
  const art=createMiningArt()
  const rock=createMineralMesh(node,art)
  const ore=createMineralMesh({...node,id:"ore",item_id:"iron_ore"},art)
  assert.ok(rock.geometry.attributes.position.count>=1000)
  assert.ok(rock.geometry.attributes.color.array.every(Number.isFinite))
  assert.ok(rock.geometry.attributes.normal.array.every(Number.isFinite))
  rock.geometry.computeBoundingBox()
  assert.ok(rock.geometry.boundingBox.min.y+rock.position.y<0)
  assert.ok(rock.geometry.boundingBox.max.y+rock.position.y>1)
  assert.equal(rock.material.map,ore.material.map)
  assert.equal(rock.material.bumpMap,art.relief)
  assert.notDeepEqual(rock.geometry.attributes.color.array,ore.geometry.attributes.color.array)
  art.dispose()
})

test("visual impact resolves actual mineral surface even with an offset parent transform",()=>{
  const art=createMiningArt(),parent=new THREE.Group(),marker=new THREE.Group()
  parent.position.set(12,4,-20);parent.rotation.y=.6
  marker.position.set(node.x,node.y,node.z)
  marker.userData.mineralMesh=createMineralMesh(node,art)
  marker.add(marker.userData.mineralMesh);parent.add(marker)
  const hit=depositHit(node,pose)
  assert.ok(hit)
  const impact=mineralImpact(parent,marker,pose,hit)
  assert.ok(impact.normal?.length()>.99)
  assert.ok(impact.z>node.z)
  assert.notEqual(impact.z,hit.z)
  assert.ok(impact.z< -1.5)
  art.dispose()
})

test("cutter's emitter and impact effects update during aim; no heat or sparks in air",()=>{
  const art=createMiningArt(),view=createCutterView()
  const effect=createMiningBeam(art)
  const start=updateCutterView(view,pose,{ready:true,firing:true,charge:.8})
  assert.ok(start.toArray().every(Number.isFinite))
  assert.ok(view.tool.children.length>30)
  const hit=depositHit(node,pose)
  updateMiningBeam(effect,start,hit,true,100,.65)
  assert.equal(effect.impact.visible,true)
  assert.equal(effect.sparks.visible,true)
  assert.ok(effect.sparkPositions.every(Number.isFinite))
  assert.ok(effect.fracture.scale.x>.5)
  updateMiningBeam(effect,start,{x:1,y:2,z:-4},false,200)
  assert.equal(effect.group.visible,true)
  assert.equal(effect.sparks.visible,false)
  assert.equal(effect.fracture.visible,false)
  assert.equal(effect.impact.visible,false)
  art.dispose()
})

test("successful-cut breakup is short lived and its fragment matrices are finite",()=>{
  const art=createMiningArt(),burst=createMineralBreakup(node,art,100)
  assert.equal(burst.chunks.count,14)
  assert.equal(updateMineralBreakup(burst,450),true)
  assert.ok(burst.chunks.instanceMatrix.array.every(Number.isFinite))
  assert.equal(updateMineralBreakup(burst,100+BREAKUP_MS),false)
  art.dispose()
})
