// Bounded reader for AI3D's native static EQG profile. No legacy world generation.
const MAX_ARCHIVE=256*1024*1024, MAX_EXPANDED=128*1024*1024
const DIRECTORY=0x61580ac9
const decoder=new TextDecoder("utf-8",{fatal:true})
function require(ok,message){if(!ok)throw new Error("EQG: "+message)}
function view(bytes){return new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength)}
function ascii(bytes){return decoder.decode(bytes)}
function word(d,p){require(p>=0&&p+4<=d.byteLength,"truncated integer");return d.getUint32(p,true)}
export function pfsNameCRC(name){
  let crc=0
  for(const byte of new TextEncoder().encode(name+"\0")){
    crc=(crc^(byte<<24))>>>0
    for(let i=0;i<8;i++)crc=((crc<<1)^((crc&0x80000000)?0x04c11db7:0))>>>0
  }
  return crc
}
async function inflateBlock(bytes,size){
  require(typeof DecompressionStream==="function","zlib decoder unavailable")
  const reader=new Blob([bytes]).stream().pipeThrough(new DecompressionStream("deflate")).getReader()
  const out=new Uint8Array(size);let pos=0
  try{
    for(;;){
      const {done,value}=await reader.read();if(done)break
      require(pos+value.length<=size,"inflated block exceeds declared length")
      out.set(value,pos);pos+=value.length
    }
    require(pos===size,"inflated block length mismatch")
    return out
  }finally{await reader.cancel().catch(()=>{});reader.releaseLock()}
}
export async function readPfs(input,{inflate=inflateBlock,onProgress=null}={}){
  const raw=input instanceof Uint8Array?input:new Uint8Array(input),d=view(raw)
  require(raw.length>=16&&raw.length<=MAX_ARCHIVE,"archive size outside limits")
  require(ascii(raw.subarray(4,8))==="PFS "&&word(d,8)===0x20000,"unsupported PFS header")
  const directory=word(d,0),count=word(d,directory)
  require(directory>=12&&count>=2&&count<=515&&directory+4+count*12===raw.length,"invalid directory")
  const records=[],keys=new Set();let total=0
  for(let i=0;i<count;i++){
    const p=directory+4+i*12,crc=word(d,p),start=word(d,p+4),size=word(d,p+8)
    require(!keys.has(crc)&&start>=12&&start<directory&&size>0,"invalid or duplicate entry")
    keys.add(crc);total+=size;require(total<=MAX_EXPANDED,"expanded size limit exceeded")
    records.push({crc,start,size})
  }
  records.sort((a,b)=>a.start-b.start)
  require(records[0].start===12&&keys.has(DIRECTORY),"missing PFS filename directory")
  const entries=new Map();let processed=0,reported=0
  for(let i=0;i<records.length;i++){
    const {crc,start,size}=records[i],end=records[i+1]?.start??directory
    require(start<end,"overlapping entries")
    let cursor=start,written=0
    const data=new Uint8Array(size)
    while(written<size){
      require(cursor+8<=end,"truncated block header")
      const compressed=word(d,cursor),expanded=word(d,cursor+4);cursor+=8
      require(compressed>0&&compressed<=16384&&expanded>0&&expanded<=8192&&expanded<=size-written&&cursor+compressed<=end,"invalid block bounds")
      const block=await inflate(raw.subarray(cursor,cursor+compressed),expanded)
      require(block instanceof Uint8Array&&block.length===expanded,"invalid inflated block")
      data.set(block,written);written+=expanded;cursor+=compressed
      processed+=expanded
      if(onProgress&&(processed-reported>=512*1024||processed===total)){
        reported=processed;await onProgress(processed,total)
      }
    }
    require(cursor===end,"entry gap or trailing compressed bytes")
    entries.set(crc,data)
  }
  const names=entries.get(DIRECTORY),nd=view(names),n=word(nd,0)
  require(n===count-1,"filename count mismatch")
  let p=4;const result=new Map()
  for(let i=0;i<n;i++){
    const len=word(nd,p);p+=4
    require(len>=2&&len<=64&&p+len<=names.length&&names[p+len-1]===0,"invalid filename")
    const name=ascii(names.subarray(p,p+len-1));p+=len
    require(/^[a-z0-9_]+\.(ter|zon|png)$/.test(name)&&!result.has(name),"unsupported or duplicate filename")
    const crc=pfsNameCRC(name)
    require(crc!==DIRECTORY&&entries.has(crc),"filename checksum mismatch")
    result.set(name,entries.get(crc));entries.delete(crc)
  }
  require(p===names.length&&entries.size===1,"unmatched archive entries")
  return result
}
function stringAt(strings,offset){
  require(offset<strings.length&&(offset===0||strings[offset-1]===0),"invalid string offset")
  const end=strings.indexOf(0,offset)
  require(end>=offset&&end-offset<=256,"invalid string")
  return ascii(strings.subarray(offset,end))
}
export function readEqgt(raw){
  const d=view(raw)
  require(raw.length>=24&&ascii(raw.subarray(0,4))==="EQGT"&&word(d,4)===2,"expected EQGT v2")
  const sl=word(d,8),nm=word(d,12),nv=word(d,16),nt=word(d,20)
  require(sl>0&&sl<=1024*1024&&nm>0&&nm<=512&&nv>0&&nv<=4000000&&nt>0&&nt<=2000000,"invalid terrain counts")
  require(24+sl+nm*28+nv*32+nt*20===raw.length,"terrain length mismatch")
  const strings=raw.subarray(24,24+sl),materials=[]
  let p=24+sl
  for(let i=0;i<nm;i++,p+=28){
    require(word(d,p)===i&&word(d,p+12)===1&&word(d,p+20)===2,"unsupported material record")
    const name=stringAt(strings,word(d,p+4)),shader=stringAt(strings,word(d,p+8))
    require(["Opaque_MaxCB1.fx","Chroma_MaxC1.fx","Alpha_MaxC1.fx"].includes(shader),"unsupported shader")
    require(stringAt(strings,word(d,p+16))==="e_TextureDiffuse0","unsupported texture property")
    const texture=stringAt(strings,word(d,p+24))
    require(/^tex_[0-9]{4}\.png$/.test(texture),"invalid texture reference")
    materials.push({name,shader,texture})
  }
  const positions=new Float32Array(nv*3),normals=new Float32Array(nv*3),uvs=new Float32Array(nv*2)
  for(let i=0;i<nv;i++,p+=32){
    const a=Array.from({length:8},(_,k)=>d.getFloat32(p+k*4,true))
    require(a.every(v=>Number.isFinite(v)&&Math.abs(v)<=1e9),"invalid vertex")
    // EQG east/north/up -> Three.js east/up/south.
    positions.set([a[0],a[2],-a[1]],i*3)
    normals.set([a[3],a[5],-a[4]],i*3)
    uvs.set([a[6],a[7]],i*2)
  }
  const counts=new Uint32Array(nm)
  const start=p
  for(let i=0;i<nt;i++,p+=20){
    const a=word(d,p),b=word(d,p+4),c=word(d,p+8),m=word(d,p+12),flags=word(d,p+16)
    require(a<nv&&b<nv&&c<nv&&m<nm&&(flags===65536||flags===65537),"invalid triangle reference")
    counts[m]+=3
  }
  const groups=[],offsets=new Uint32Array(nm);let offset=0
  for(let m=0;m<nm;m++){offsets[m]=offset;if(counts[m])groups.push({start:offset,count:counts[m],materialIndex:m});offset+=counts[m]}
  const indices=new Uint32Array(nt*3),triangleFlags=new Uint32Array(nt)
  p=start
  for(let i=0;i<nt;i++,p+=20){
    const m=word(d,p+12),j=offsets[m];offsets[m]+=3
    indices[j]=word(d,p);indices[j+1]=word(d,p+4);indices[j+2]=word(d,p+8);triangleFlags[j/3]=word(d,p+16)
  }
  return {positions,normals,uvs,indices,triangleFlags,groups,materials,vertexCount:nv,triangleCount:nt}
}
function verifyZone(raw,zone){
  const d=view(raw)
  require(raw.length>=28&&ascii(raw.subarray(0,4))==="EQGZ"&&word(d,4)===1,"expected EQGZ v1")
  const sl=word(d,8)
  require(sl>0&&sl<=1024&&word(d,12)===1&&word(d,16)===1&&word(d,20)===0&&word(d,24)===0&&raw.length===28+sl+40,"unsupported zone layout")
  const s=raw.subarray(28,28+sl),p=28+sl
  require(stringAt(s,word(d,p))===zone+".ter"&&word(d,p+4)===0&&stringAt(s,word(d,p+8))===zone,"zone identity mismatch")
  for(let j=12;j<36;j+=4)require(word(d,p+j)===0,"nonidentity zone transform")
  require(d.getFloat32(p+36,true)===1,"unsupported zone scale")
}
export async function readStaticEqg(input,zone,options){
  require(typeof zone==="string"&&/^[a-z][a-z0-9_]{0,31}$/.test(zone),"invalid zone name")
  const files=await readPfs(input,options)
  require(files.has(zone+".ter")&&files.has(zone+".zon"),"missing zone resources")
  verifyZone(files.get(zone+".zon"),zone)
  const mesh=readEqgt(files.get(zone+".ter")),textures=new Map()
  for(const {texture} of mesh.materials){
    if(textures.has(texture))continue
    const png=files.get(texture)
    require(png&&png.length>=33&&png.length<=8*1024*1024&&[137,80,78,71,13,10,26,10].every((v,i)=>png[i]===v)&&ascii(png.subarray(12,16))==="IHDR","invalid diffuse PNG")
    const d=view(png),w=d.getUint32(16),h=d.getUint32(20)
    require(w>0&&h>0&&w<=1024&&h<=1024,"texture dimensions outside limits")
    textures.set(texture,png)
  }
  require(files.size===textures.size+2,"unexpected archive entries")
  return {...mesh,textures,zone}
}
