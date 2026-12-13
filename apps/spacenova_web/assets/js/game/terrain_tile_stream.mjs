import {TerrainTileCache, validTileKey, TILE_BYTES} from "./planetary_terrain.mjs"

const sleep = ms => new Promise(resolve => setTimeout(resolve, ms))
const id = key => key.join(":")

// A single serial stream per preview. No timer runs while idle; every request
// uses the existing authenticated channel, never a separate socket.
export class TerrainTileStream {
  #channel = null
  #generation = 0
  #tail = Promise.resolve()
  #last = -Infinity
  #now
  #wait
  constructor({now=()=>performance.now(), wait=sleep}={}) {
    this.#now=now
    this.#wait=wait
  }
  cancel(){this.#generation++}
  async #send(channel,generation,payload) {
    const current=()=>generation===this.#generation && channel===this.#channel &&
      channel.state==="joined"
    if(!current())throw new Error("terrain request cancelled")
    const delay=550-(this.#now()-this.#last)
    if(delay>0)await this.#wait(delay)
    if(!current())throw new Error("terrain request cancelled")
    this.#last=this.#now()
    const reply=await new Promise((resolve,reject)=>{
      channel.push("terrain_tiles",payload,5000)
        .receive("ok",resolve)
        .receive("error",error=>reject(new Error(error?.reason||"terrain request rejected")))
        .receive("timeout",()=>reject(new Error("terrain request timed out")))
    })
    if(!current())throw new Error("terrain request cancelled")
    return reply
  }
  // Serial execution also prevents an abandoned preview from overlapping
  // requests from a newly opened one. One revision-scoped cache per load.
  load(channel,keys,onTile=()=>{}) {
    if(!channel||!Array.isArray(keys)||keys.length<1||keys.length>64||
       !keys.every(validTileKey)||new Set(keys.map(id)).size!==keys.length)
      return Promise.reject(new Error("invalid preview tile set"))
    const generation=++this.#generation
    if(channel!==this.#channel){this.#channel=channel;this.#last=-Infinity}
    const requested=keys.map(k=>[...k])
    const run=async()=>{
      const info=await this.#send(channel,generation,{op:"info"})
      if(info?.body_id!=="earth"||info.datum!=="EGM2008"||info.side!==33||
         info.tile_bytes!==TILE_BYTES||info.encoding!=="int32-le-decimetres"||
         info.nodata!==-2147483648||!Number.isInteger(info.max_level)||
         info.max_level<0||info.max_level>5||!Number.isInteger(info.max_tiles)||
         info.max_tiles<1||info.max_tiles>8||
         requested.some(k=>k[1]>info.max_level))
        throw new Error("incompatible terrain metadata")
      const cache=new TerrainTileCache(64)
      cache.setRevision(info.revision)
      for(let i=0;i<requested.length;i+=info.max_tiles){
        const batch=requested.slice(i,i+info.max_tiles)
        const response=await this.#send(channel,generation,{
          op:"tiles",revision:info.revision,keys:batch
        })
        if(!Array.isArray(response?.tiles)||response.tiles.length!==batch.length||
           response.tiles.some((t,j)=>!validTileKey(t?.key)||id(t.key)!==id(batch[j])))
          throw new Error("unexpected terrain tile keys")
        cache.accept(response)
        for(const key of batch)onTile(cache.get(key))
      }
      return {revision:info.revision,count:cache.size}
    }
    const work=this.#tail.then(run)
    this.#tail=work.catch(()=>{})
    return work
  }
}
