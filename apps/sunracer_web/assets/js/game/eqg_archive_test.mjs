import test from "node:test"
import assert from "node:assert/strict"
import {deflateSync,inflateSync} from "node:zlib"
import {pfsNameCRC,readPfs,readStaticEqg,readEqgt} from "./eqg_archive.mjs"
const u=(...values)=>{const b=Buffer.alloc(values.length*4);values.forEach((v,i)=>b.writeUInt32LE(v>>>0,i*4));return b}
const f=(...values)=>{const b=Buffer.alloc(values.length*4);values.forEach((v,i)=>b.writeFloatLE(v,i*4));return b}
const join=(...parts)=>Buffer.concat(parts)
function strings(){
  const parts=[];let size=0
  return {add(s){const b=Buffer.from(s+"\0"),p=size;parts.push(b);size+=b.length;return p},bytes(){return join(...parts)}}
}
function fixture(){
  const s=strings(),property=s.add("e_TextureDiffuse0"),opaque=s.add("Opaque_MaxCB1.fx"),alpha=s.add("Alpha_MaxC1.fx"),texture=s.add("tex_0000.png"),m0=s.add("mat_0000"),m1=s.add("mat_0001")
  const ter=join(Buffer.from("EQGT"),u(2,s.bytes().length,2,3,2),s.bytes(),u(0,m0,opaque,1,property,2,texture,1,m1,alpha,1,property,2,texture),
    f(1,2,3,0,0,1,0,0,4,5,6,0,0,1,1,0,7,8,9,0,0,1,0,1),u(0,1,2,1,65537,0,2,1,0,65536))
  const z=strings(),model=z.add("gateway.ter"),name=z.add("gateway")
  const zon=join(Buffer.from("EQGZ"),u(1,z.bytes().length,1,1,0,0),z.bytes(),u(model,0,name,0,0,0,0,0,0),f(1))
  const png=Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=","base64")
  return new Map([["gateway.ter",ter],["gateway.zon",zon],["tex_0000.png",png]])
}
function pack(files){
  const names=join(u(files.size),...[...files.keys()].map(name=>join(u(name.length+1),Buffer.from(name+"\0"))))
  const records=[],blocks=[];let pos=12
  for(const [crc,raw] of [...[...files].map(([name,data])=>[pfsNameCRC(name),data]),[0x61580ac9,names]]){
    records.push([crc,pos,raw.length])
    for(let i=0;i<raw.length;i+=8192){
      const block=raw.subarray(i,i+8192),compressed=deflateSync(block),encoded=join(u(compressed.length,block.length),compressed)
      blocks.push(encoded);pos+=encoded.length
    }
  }
  records.sort((a,b)=>a[0]-b[0])
  return join(u(pos),Buffer.from("PFS "),u(0x20000),...blocks,u(records.length),...records.map(r=>u(...r)))
}
const options={inflate:(bytes,size)=>inflateSync(bytes,{maxOutputLength:size})}
test("AI3D static archive reconstructs coordinates, material groups and flags",async()=>{
  const result=await readStaticEqg(pack(fixture()),"gateway",options)
  assert.deepEqual([...result.positions],[1,3,-2,4,6,-5,7,9,-8])
  assert.deepEqual([...result.normals],[0,1,-0,0,1,-0,0,1,-0])
  assert.deepEqual([...result.indices],[0,2,1,0,1,2])
  assert.deepEqual([...result.triangleFlags],[65536,65537])
  assert.deepEqual(result.groups,[{start:0,count:3,materialIndex:0},{start:3,count:3,materialIndex:1}])
  assert.equal(result.textures.size,1)
})
test("browser-compatible zlib stream path reads the same fixture",async()=>{
  const result=await readStaticEqg(pack(fixture()),"gateway")
  assert.equal(result.triangleCount,2)
})
test("reject invalid bounds, missing textures and mismatched zone identity",async()=>{
  const arc=pack(fixture()),bad=Buffer.from(arc);bad.writeUInt32LE(0xffffffff,12)
  await assert.rejects(readPfs(bad,options),/block bounds/)
  await assert.rejects(readStaticEqg(arc,"wrong",options),/missing zone/)
  const missing=fixture();missing.delete("tex_0000.png")
  await assert.rejects(readStaticEqg(pack(missing),"gateway",options),/diffuse PNG/)
  const ter=Buffer.from(fixture().get("gateway.ter"));ter.writeUInt32LE(99,ter.length-8)
  assert.throws(()=>readEqgt(ter),/triangle reference/)
  await assert.rejects(readPfs(arc.subarray(0,-1),options),/directory/)
})
test("reject decompression length mismatch",async()=>{
  await assert.rejects(readPfs(pack(fixture()),{inflate:()=>new Uint8Array(0)}),/inflated block/)
})
