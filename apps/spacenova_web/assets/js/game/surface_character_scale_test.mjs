import test from "node:test"
import assert from "node:assert/strict"
import * as THREE from "three"
import {GreenStarbaseInterior} from "./green_starbase_interior.js"
import {StationPilotModels} from "./station_pilot_models.mjs"
import {attendantPartPose,fitImportedAttendant,surfaceCharacterFloor} from "./surface_character_scale.mjs"

const close = (a,b) => assert.ok(Math.abs(a-b)<1e-5, `${a} != ${b}`)
const npc={id:"return_shuttle",name:"Shuttle Attendant",role:"Transit",
  x:0,z:0,color:0x58a8ce}

test("human-scale fallback preserves contact and stands 1.8 m tall after asynchronous art activation",()=>{
  // Exercise real procedural construction without creating the terrain renderer.
  const room=Object.create(GreenStarbaseInterior.prototype)
  Object.assign(room,{THREE,layout:"surface",node:new THREE.Group(),materials:[],
    geometries:[],attendantParts:[],importedCharacters:[],attendantsLoaded:false,
    humanScaleAttendants:false})
  room.buildAttendants([npc])
  const bounds=()=>new THREE.Box3().setFromObject(room.node)
  assert.ok(bounds().max.y-bounds().min.y>8)
  room.ai3dGatewayActive=true
  room.syncSurfaceCharacterScale()
  const b=bounds()
  close(b.min.y,surfaceCharacterFloor(0,0))
  close(b.max.y-b.min.y,1.8)
  const head=room.node.getObjectByName("attendant:return_shuttle:head")
  close(head.position.x,0)
  room.ai3dGatewayActive=false
  room.syncSurfaceCharacterScale()
  assert.ok(bounds().max.y-bounds().min.y>8)
  for(const r of [...room.materials,...room.geometries])r.dispose()
})

test("imported attendant anchor scales at its own contact location",()=>{
  const model=new THREE.Group()
  model.position.set(5,-4.65,-8)
  fitImportedAttendant(model,true)
  close(model.scale.x*8.5,1.8)
  close(model.position.y,surfaceCharacterFloor(5,-8))
  assert.equal(model.position.x,5)
  assert.equal(model.position.z,-8)
  fitImportedAttendant(model,false)
  assert.equal(model.scale.x,1)
  assert.equal(model.position.y,-4.65)
  assert.deepEqual(attendantPartPose(npc,1,2,3,false),{x:1,y:2,z:3,scale:1})
})

test("remote Earth pilots use human scale while orbital pilots retain original dimensions",()=>{
  const parent=new THREE.Group()
  const models=new StationPilotModels(THREE,parent)
  const row={player_id:9,pilot_name:"Pilot",room_id:"earth_surface",x:0,z:0,yaw:0}
  models.update([row],1,0,true)
  const root=models.models.get(9).root
  const b=new THREE.Box3().setFromObject(root)
  close(b.min.y,surfaceCharacterFloor(0,0))
  close(b.max.y-b.min.y,1.8)
  models.update([{...row,room_id:"main_hangar"}],1,0,true)
  assert.equal(root.scale.x,1)
  assert.equal(root.position.y,0)
  models.dispose()
})

test("Gateway crew stand on their surveyed floors with distinct uniforms and equipment",()=>{
  const room=Object.create(GreenStarbaseInterior.prototype)
  Object.assign(room,{THREE,layout:"surface",node:new THREE.Group(),materials:[],
    geometries:[],attendantParts:[],importedCharacters:[],attendantsLoaded:false,
    ai3dGatewayActive:true,compiledSurfaceId:"eqg:test"})
  const posts=[
    {...npc,id:"yard_supervisor",x:12,z:-15.5,color:0xf48b32,ground_y:0.2,detail:"cap"},
    {...npc,id:"anika_rao",x:12,z:-42.5,color:0x32cc93,ground_y:0.2,detail:"goggles"},
    {...npc,id:"elias_mercer",x:-18,z:16.5,color:0xaa83f7,ground_y:0.2,detail:"scanner"}
  ]
  room.buildAttendants([npc,...posts])
  room.syncSurfaceCharacterScale(true)
  for(const post of posts){
    const b=new THREE.Box3()
    for(const part of room.attendantParts) if(part.npc===post)b.expandByObject(part.mesh)
    close(b.min.y,post.ground_y)
    close(b.max.y-b.min.y,1.8)
    const torso=room.node.getObjectByName("attendant:"+post.id+":torso")
    close(torso.position.x,post.x)
    close(torso.position.z,post.z)
    assert.equal(torso.material.color.getHex(),post.color)
    assert.ok(room.node.getObjectByName("uniform:"+post.id+":"+post.detail))
  }
  for(const r of [...room.materials,...room.geometries])r.dispose()
})
