import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {createProjectorView,updateProjectorView} from "./surface_projector_view.mjs"

test("projector is a distinct metre-scale first-person tool with a moving pose and power indicators",()=>{
  const view=createProjectorView()
  assert.equal(view.root.visible,false)
  assert.equal(view.root.name,"groundside-construction-projector-view")
  const size=new THREE.Box3().setFromObject(view.tool).getSize(new THREE.Vector3())
  assert.ok(size.x>.18&&size.x<.3&&size.y>.2&&size.y<.4&&size.z>.3&&size.z<.5)
  updateProjectorView(view,{x:1,y:0,z:2,yaw:0,pitch:0},{ready:true,charge:1})
  assert.equal(view.root.visible,true)
  const position=view.tool.position.clone()
  updateProjectorView(view,{x:2,y:0,z:2,yaw:.5,pitch:-.1},{ready:true,charge:.4,projecting:true})
  assert.ok(view.tool.position.distanceTo(position)>.1)
  assert.equal(view.bars.filter(bar=>bar.material.color.getHex()===0x60cfc5).length,2)
  assert.equal(view.glass.color.getHex(),0x91ffdf)
  updateProjectorView(view,null)
  assert.equal(view.root.visible,false)
})
