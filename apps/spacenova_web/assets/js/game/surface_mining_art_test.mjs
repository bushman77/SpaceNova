import test from "node:test"
import assert from "node:assert/strict"
import {visualHash,mineralNoise,rockSample,mineralTile,sparkSample,fragmentSample} from "./surface_mining_art.mjs"

test("mineral shapes are deterministic, varied by node, and retain metre-scale bounds",()=>{
  const seed=visualHash("granite:302"),other=visualHash("granite:303")
  let different=0
  for(let i=0;i<100;i++){
    const y=i/99*2-1,a=i*2.399963,r=Math.sqrt(1-y*y)
    const xyz=[Math.cos(a)*r,y,Math.sin(a)*r]
    const rock=rockSample(...xyz,seed)
    assert.deepEqual(rock,rockSample(...xyz,seed))
    assert.ok(rock.point.every(Number.isFinite))
    assert.ok(Math.max(...rock.point.map(Math.abs))<1.4)
    assert.ok(rock.color.every(c=>c>=0&&c<=1))
    if(rock.point.some((v,j)=>Math.abs(v-rockSample(...xyz,other).point[j])>.01))different++
    const ore=rockSample(...xyz,seed,true)
    assert.deepEqual(rock.point,ore.point)
    assert.ok(ore.color.every(c=>c>=0&&c<=1))
  }
  assert.ok(different>50)
})

test("tileable relief and albedo are deterministic, varied and valid RGBA maps",()=>{
  for(const [x,y] of [[.1,.7],[1.5,6.2],[-1.8,2.07]]){
    assert.ok(Math.abs(mineralNoise(x,y,0,22,8)-mineralNoise(x+8,y-8,0,22,8))<1e-12)
  }
  const a=mineralTile(32),b=mineralTile(32)
  assert.deepEqual(a,b)
  for(const data of [a.color,a.bump]){
    assert.equal(data.length,32*32*4)
    assert.ok(new Set(data).size>20)
    for(let i=3;i<data.length;i+=4)assert.equal(data[i],255)
  }
})

test("spark trajectories and breakup pieces are reproducible and bounded",()=>{
  for(const time of [0,.015,1.03,50.7,10000]){
    for(let i=0;i<28;i++){
      const s=sparkSample(i,time)
      assert.deepEqual(s,sparkSample(i,time))
      assert.ok(s.age>=0&&s.age<=s.lifetime)
      assert.ok(s.brightness>=0&&s.brightness<=1)
      assert.ok(s.speed<3&&s.spread<2)
    }
  }
  const seed=visualHash("deposit")
  const parts=Array.from({length:14},(_,i)=>fragmentSample(seed,i))
  assert.equal(new Set(parts.map(p=>p.rotation)).size,14)
  assert.ok(parts.every(p=>p.size>=.045&&p.size<=.145))
})
