import test from "node:test"
import assert from "node:assert/strict"
import {vegetationClass,decodeVegetation,geographicTrees,treeLodPlan,treeLodProfile} from "./earth_vegetation.mjs"
test("land cover is bounded; non-forest and missing classes do not grow trees",()=>{
  const cells=new Uint8Array(800*800).fill(10)
  cells[0]=30;cells[cells.length-1]=80
  assert.equal(vegetationClass(-8000,-8000,cells),30)
  assert.equal(vegetationClass(7999,7999,cells),80)
  assert.equal(vegetationClass(8000,0,cells),null)
  assert.equal(decodeVegetation({}),null)
  const tile={i:16,j:16,x:250,z:250},opts={hasData:true,imported:true,heightAt:()=>0,datum:2270}
  const forest=geographicTrees(tile,{...opts,classAt:()=>10})
  assert.ok(forest.length>0)
  assert.deepEqual(forest,geographicTrees(tile,{...opts,classAt:()=>10}))
  assert.ok(forest.every(t=>Math.max(Math.abs(t.x),Math.abs(t.z))>=120))
  for(const c of [20,30,40,50,60,70,80,90,95,100,null])
    assert.deepEqual(geographicTrees(tile,{...opts,classAt:()=>c}),[])
  assert.deepEqual(geographicTrees(tile,{...opts,classAt:()=>10,heightAt:x=>x}),[])
})
test("LOD has bounded budgets and never duplicates a tree",()=>{
  const trees=Array.from({length:5000},(_,i)=>({id:String(i),x:i/2,z:0}))
  for(const low of [true,false]){
    const p=treeLodProfile(low),plan=treeLodPlan(trees,0,0,low)
    const all=Object.values(plan).flat()
    assert.equal(all.length,new Set(all.map(t=>t.id)).size)
    for(const tier of ["near","mid","cross","far"])assert.ok(plan[tier].length<=p[tier+"Cap"])
    assert.ok(plan.near.every(t=>t.x<=p.near))
    assert.ok(plan.mid.every(t=>t.x<=p.mid))
    assert.ok(plan.cross.every(t=>t.x<=p.cross))
    assert.ok(all.every(t=>t.x<=p.far))
    assert.deepEqual(plan,treeLodPlan(trees,0,0,low))
  }
})
test("distance changes LOD without changing tree location",()=>{
  const trees=[{id:"tree",x:0,z:0}]
  assert.equal(treeLodPlan(trees,20,0).near[0],trees[0])
  assert.equal(treeLodPlan(trees,200,0).near[0],trees[0])
  assert.equal(treeLodPlan(trees,600,0).mid[0],trees[0])
  assert.equal(treeLodPlan(trees,1000,0).cross[0],trees[0])
  assert.equal(treeLodPlan(trees,3000,0).far[0],trees[0])
  assert.equal(treeLodPlan(trees,3000,0,false,2500).far.length,0)
  assert.equal(treeLodPlan(trees,4100,0).far.length,0)
})

test("far forest remains represented across the selected view instead of exhausting nearest tiles",()=>{
  const trees=Array.from({length:12000},(_,i)=>({id:String(i),x:1201+i*2799/12000,z:0}))
  const plan=treeLodPlan(trees,0,0,false,4000)
  assert.equal(plan.far.length,treeLodProfile().farCap)
  assert.ok(plan.far.some(t=>t.x>3900))
  assert.ok(plan.far.some(t=>t.x<1300))
  assert.deepEqual(plan,treeLodPlan(trees,0,0,false,4000))
  assert.ok(treeLodPlan(trees,0,0,false,1500).far.every(t=>t.x<=1500))
})

test("middle tree budget uses actual per-species triangle cost",()=>{
  const trees=Array.from({length:1000},(_,i)=>({id:String(i),x:350+i*.3,z:0,
    type:i%2?"pine":"fir"}))
  const costs={pine:4986,fir:9715}
  const profile=treeLodProfile()
  const plan=treeLodPlan(trees,0,0,false,4000,costs)
  const count=plan.mid.reduce((total,t)=>total+costs[t.type],0)
  assert.ok(count<=profile.midTriangleBudget)
  assert.ok(plan.mid.length>Math.floor(profile.midTriangleBudget/12000))
  assert.ok(plan.mid.length<=profile.midCap)
  const conservative=treeLodPlan(trees,0,0,false,4000)
  assert.ok(conservative.mid.length*12000<=profile.midTriangleBudget)
})
