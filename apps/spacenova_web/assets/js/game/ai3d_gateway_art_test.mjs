import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {gatewayContract,matchesGateway,holdDoorsOpen,sampleDoors} from "./ai3d_gateway_art.mjs"

test("local art requires all six exact server footprints and matching pack digest",()=>{
  const digest="0123456789abcdef"
  const ids=["terminal","freight","inspection","power","habitation","research"]
  const walls=ids.map((id,i)=>({kind:"wall",facility_id:"sol:surface:earth:ai3d_"+digest+":"+id,
    x:i*5,z:10,width_m:4,depth_m:6}))
  const contract=gatewayContract(walls)
  assert.ok(contract)
  const manifest={digest,buildings:ids.map((id,i)=>({id,bounds_xy:[i*5-2,-13,i*5+2,-7]}))}
  assert.equal(matchesGateway(manifest,contract),true)
  assert.equal(matchesGateway({...manifest,digest:"ffffffffffffffff"},contract),false)
  assert.equal(gatewayContract(walls.slice(1)),null)
  manifest.buildings[0].bounds_xy[0]+=1
  assert.equal(matchesGateway(manifest,contract),false)
})

test("walkable layout holds door leaves at the exported final animation pose",()=>{
  const ids=["terminal","freight","inspection","power","habitation","research"]
  const contract=gatewayContract(ids.map((id,i)=>({kind:"wall",
    facility_id:"sol:surface:earth:ai3dwalk_0123456789abcdef:"+id,x:i*5,z:0,width_m:4,depth_m:4})))
  assert.equal(contract.walkable,true)
  const scene=new THREE.Group(),door=new THREE.Object3D()
  door.name="door_leaf";scene.add(door)
  const clip=new THREE.AnimationClip("door_leaf_open",1,[
    new THREE.VectorKeyframeTrack("door_leaf.position",[0,1],[0,0,0,1.1,0,0])
  ])
  holdDoorsOpen(THREE,{scene,animations:[clip]})
  assert.ok(Math.abs(door.position.x-1.1)<1e-6)
})

test("automatic door samples the server fraction and preserves static footprint contract",()=>{
  const ids=["terminal","freight","inspection","power","habitation","research"]
  const contract=gatewayContract(ids.map((id,i)=>({kind:"wall",
    facility_id:"sol:surface:earth:ai3dauto_0123456789abcdef:"+id,x:i*5,z:0,width_m:4,depth_m:4})))
  assert.equal(contract.automatic,true)
  assert.equal(contract.walkable,true)
  const scene=new THREE.Group(),door=new THREE.Object3D()
  door.name="door_leaf";scene.add(door)
  const clip=new THREE.AnimationClip("door_leaf_open",1,[
    new THREE.VectorKeyframeTrack("door_leaf.position",[0,1],[0,0,0,2,0,0])
  ])
  const gltf={scene,animations:[clip]}
  sampleDoors(THREE,gltf,.5)
  assert.equal(door.position.x,1)
  sampleDoors(THREE,gltf,0)
  assert.equal(door.position.x,0)
})
