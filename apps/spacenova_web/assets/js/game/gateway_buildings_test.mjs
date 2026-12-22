import test from "node:test"
import assert from "node:assert/strict"
import {existsSync,readFileSync} from "node:fs"
import {createHash} from "node:crypto"
import {inflateSync} from "node:zlib"
import {fileURLToPath} from "node:url"
import {join} from "node:path"
import {openGatewayBuildings} from "./gateway_buildings.mjs"
import {readStaticEqg} from "./eqg_archive.mjs"
import {withGatewayTreeCollision} from "./eqg_tree_collision.mjs"
import {createLocalCollision} from "./compiled_local_collision.mjs"
import {REQUIRED_EARTH_ID} from "./world_assets.mjs"

const sha = REQUIRED_EARTH_ID.slice(4)
const root = process.env.SPACENOVA_EQG_ASSETS || fileURLToPath(new URL("../../../../../assets",import.meta.url))
const archive = join(root,"systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg")

test("unknown revisions stay untouched and mismatched doors fail before editing",()=>{
  const m={groups:[],indices:new Uint32Array([0,1,2])}
  openGatewayBuildings(m,"unknown")
  assert.throws(()=>openGatewayBuildings(m,sha),/geometry mismatch/)
  assert.deepEqual([...m.indices],[0,1,2])
})

test("float32 slab beats terrain at grade and permits a 20 cm step",()=>{
  const world=createLocalCollision({
    positions:new Float32Array([-2,0,-2, 2,0,-2, 0,0,2, 0,0.2,-1, 1,0.2,-1, 0,0.2,1]),
    indices:[0,1,2,3,4,5],triangleFlags:[65536,65536]
  })
  assert.equal(world.step(-0.06,0,0.06,0),Math.fround(0.2))
  assert.equal(world.step(0.06,0,-0.06,0),0)
})

function walk(world,route){
  let [x,z]=route[0]
  for(const [nx,nz] of route.slice(1)){
    const count=Math.ceil(Math.hypot(nx-x,nz-z)/0.15)
    const fromX=x,fromZ=z
    for(let k=1;k<=count;k++){
      const tx=fromX+(nx-fromX)*k/count,tz=fromZ+(nz-fromZ)*k/count
      assert.notEqual(world.step(x,z,tx,tz),null,`blocked at ${tx}, ${tz}`)
      x=tx
      z=tz
    }
  }
}

test("real Gateway lets pilots walk to every indoor post and back, with adjacent walls intact",
  {skip:!existsSync(archive) && "Gateway EQG is not installed"},async()=>{
    const bytes=readFileSync(archive)
    assert.equal(createHash("sha256").update(bytes).digest("hex"),sha)
    const m=await readStaticEqg(bytes,"continental_gateway",{inflate:b=>inflateSync(b)})
    const before=m.triangleFlags.slice()
    openGatewayBuildings(m,sha)
    let removed=0
    for(let t=0;t<before.length;t++){
      if(before[t]===m.triangleFlags[t])continue
      removed++
      assert.equal(m.indices[3*t],m.indices[3*t+1])
      assert.equal(m.indices[3*t],m.indices[3*t+2])
    }
    assert.equal(removed,4*48)
    const world=createLocalCollision(withGatewayTreeCollision(m,sha).mesh)
    for(const [door,road,x,z] of [
      [-15.3175,-6,-16.5,-15.5],[11.0605,-6,12,-15.5],
      [11.0605,-33,12,-42.5],[-18,25,-18,16.5]
    ]){
      const route=[[0,8],[0,road],[door,road],[door,z],[x,z]]
      walk(world,route)
      walk(world,route.reverse())
      assert.ok(Math.abs(world.ground(x,z)-0.2)<1e-6)
      assert.equal(world.clearBox(door-2.1,door-1.9,z,road,0.5,1.8),false)
    }
    // The power station and habitation doors stay shut.
    assert.equal(world.clearBox(15.9,16.1,20,22,0.5,1.8),false)
    assert.equal(world.clearBox(-23,-22.9,-40,-38,0.5,1.8),false)
  })
