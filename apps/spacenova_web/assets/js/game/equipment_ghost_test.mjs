import test from "node:test"
import assert from "node:assert/strict"
import {Box3, Vector3} from "three"
import {equipmentProposal,readEquipmentAsset,constructionPreviewModel,EquipmentGhost} from "./equipment_ghost.mjs"
test("proposal follows authoritative coordinate convention and separate rotation",()=>{
  assert.deepEqual(equipmentProposal({x:0,z:8,yaw:0}),{x:0,z:5.5,yaw:0})
  const p=equipmentProposal({x:0,z:8,yaw:Math.PI/2},Math.PI/2)
  assert.equal(p.x,2.5);assert.equal(p.z,8);assert.ok(Math.abs(p.yaw-Math.PI)<1e-8)
})
test("native equipment lookup rejects malformed digest before invoking",async()=>{
  let calls=0
  await assert.rejects(readEquipmentAsset({model_sha256:"../private",model_bytes:100},()=>{calls++}),/Invalid equipment revision/)
  assert.equal(calls,0)
})

test("masonry projection geometry matches authored envelopes and leaves a visible doorway",()=>{
  for(const blueprint of [
    {shape:"foundation",size_m:[2,.25,2]},
    {shape:"wall",size_m:[2,1.8,.28]},
    {shape:"doorway",size_m:[2,1.95,.28]}
  ]){
    const {model,material,lineMaterial}=constructionPreviewModel(blueprint)
    const box=new Box3().setFromObject(model),size=box.getSize(new Vector3())
    assert.ok(size.x<=blueprint.size_m[0]+1e-6&&size.y<=blueprint.size_m[1]+1e-6&&size.z<=blueprint.size_m[2]+1e-6)
    assert.ok(box.min.y>=-1e-6)
    if(blueprint.shape==="doorway"){
      const parts=model.children.map(mesh=>new Box3().setFromObject(mesh))
      assert.ok(parts.every(part=>!part.containsPoint(new Vector3(0,.7,0))))
    }
    assert.equal(material.transparent,true);assert.equal(material.depthWrite,false)
    assert.equal(lineMaterial.color.getHex(),0x41de99)
  }
  assert.throws(()=>constructionPreviewModel({shape:"unknown",size_m:[2,2,2]}),/Invalid/)
})


test("projector requires a separate confirmation after a successful current-position check",()=>{
  const ghost=Object.create(EquipmentGhost.prototype)
  let checks=0,placements=0
  ghost.check=()=>checks++
  ghost.placeClaim=()=>placements++
  ghost.frame=()=>{}
  ghost.active={projectorClaim:true,approved:false}
  ghost.toolAction()
  assert.equal(checks,1);assert.equal(placements,0)
  ghost.active.approved=true
  ghost.frame=()=>{ghost.active.approved=false}
  ghost.toolAction()
  assert.equal(checks,2);assert.equal(placements,0,"moving invalidates the previous approval")
  ghost.frame=()=>{}
  ghost.active.approved=true
  ghost.toolAction()
  assert.equal(placements,1)
  ghost.active={construction:true,approved:true}
  ghost.toolAction()
  assert.equal(checks,3);assert.equal(placements,1)
  let built=0
  ghost.placeFoundation=()=>built++
  ghost.active={construction:true,foundationTarget:{id:"claim"},approved:false}
  ghost.toolAction()
  assert.equal(checks,4);assert.equal(built,0)
  ghost.active.approved=true
  ghost.toolAction()
  assert.equal(built,1);assert.equal(placements,1)
})
