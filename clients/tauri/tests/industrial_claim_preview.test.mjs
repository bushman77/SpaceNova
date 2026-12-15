import test from "node:test"
import assert from "node:assert/strict"
import {createHash} from "node:crypto"
import {verifyClaimMetadata} from "../../../apps/spacenova_web/assets/js/game/industrial_claim_asset.mjs"

function fixture(uri){
  const doc={asset:{version:"2.0"},meshes:[{}],buffers:uri?[{uri}]:[]}
  let json=JSON.stringify(doc);json+=" ".repeat((4-json.length%4)%4)
  const bytes=new ArrayBuffer(20+json.length),v=new DataView(bytes)
  v.setUint32(0,0x46546c67,true);v.setUint32(4,2,true);v.setUint32(8,bytes.byteLength,true);v.setUint32(12,json.length,true);v.setUint32(16,0x4e4f534a,true)
  new Uint8Array(bytes,20).set(new TextEncoder().encode(json))
  const m={schema:"ai3d.industrial_preview.v1",runtime_id:"territorial-claim",facility_kind:"territorial_claim",commissioned:false,coordinate_convention:"metres; Y up; ground origin; front +Z",collision_size_m:[.65,1.25,.55],collision_center_m:[0,.625,0],interaction_m:[0,0,.85],interaction_radius_m:.75,glb_bytes:bytes.byteLength,glb_sha256:createHash("sha256").update(new Uint8Array(bytes)).digest("hex")}
  return [m,bytes]
}
test("local claim accepts only the uncommissioned self-contained preview",()=>{
  const [m,b]=fixture()
  assert.equal(verifyClaimMetadata(m,b),m)
  assert.throws(()=>verifyClaimMetadata({...m,commissioned:true},b),/metadata/)
  assert.throws(()=>verifyClaimMetadata({...m,interaction_m:[0,0,0]},b),/anchor/)
  assert.throws(()=>verifyClaimMetadata(...fixture("https://example.com/model.bin")),/self-contained/)
  assert.throws(()=>verifyClaimMetadata(m,new ArrayBuffer(0)),/metadata/)
})
