import {EARTH_VEGETATION_DATA} from "./earth_vegetation_data.mjs"
import {terrainHeight,GRID_STEP} from "./earth_terrain.mjs"
import {DEM_SHA256,DEM_DATUM_M} from "./earth_dem_data.mjs"
const HALF=8000,STEP=20,SIDE=800
const classes=new Set([10,20,30,40,50,60,70,80,90,95,100])
export function decodeVegetation(data){
  if(data?.version!==1||data.source!=="ESA WorldCover 2021 v200"||
     data.half!==HALF||data.step!==STEP||data.side!==SIDE||
     data.anchor?.[0]!==45||data.anchor?.[1]!==-110||
     typeof data.base64!=="string"||data.base64.length!==Math.ceil(SIDE*SIDE/3)*4)return null
  try{
    const cells=Uint8Array.from(atob(data.base64),c=>c.charCodeAt(0))
    return cells.length===SIDE*SIDE&&cells.every(v=>classes.has(v))?cells:null
  }catch{return null}
}
const cells=decodeVegetation(EARTH_VEGETATION_DATA)
export const VEGETATION_SOURCE=cells?"ESA WorldCover 2021 v200":"procedural preview"
export function vegetationClass(x,z,grid=cells){
  if(!grid||!Number.isFinite(x)||!Number.isFinite(z)||x< -HALF||x>=HALF||z< -HALF||z>=HALF)return null
  return grid[Math.floor((z+HALF)/STEP)*SIDE+Math.floor((x+HALF)/STEP)]
}
function hash(a,b,salt){
  let h=Math.imul(a+1,0x9e3779b1)^Math.imul(b+1,0x85ebca6b)^salt
  h=Math.imul(h^(h>>>16),0x7feb352d);h=Math.imul(h^(h>>>15),0x846ca68b)
  return ((h^(h>>>16))>>>0)/4294967296
}
export function geographicTrees(tile,{classAt=vegetationClass,hasData=Boolean(cells),
  heightAt=terrainHeight,datum=DEM_DATUM_M??2270,imported=Boolean(DEM_SHA256)}={}){
  const result=[]
  for(let j=0;j<20;j++)for(let i=0;i<20;i++){
    const a=tile.i*20+i,b=tile.j*20+j
    const x=tile.x-250+i*25+3+19*hash(a,b,11)
    const z=tile.z-250+j*25+3+19*hash(a,b,29)
    if(Math.max(Math.abs(x),Math.abs(z))<120)continue
    const r=hash(a,b,41)
    if(hasData){
      if(classAt(x,z)!==10||r>.85)continue
    }else{
      if(r>(.5+.5*Math.sin(x/270)*Math.cos(z/330))*.2)continue
    }
    const h=heightAt(x,z)
    const dx=(heightAt(x+GRID_STEP,z)-heightAt(x-GRID_STEP,z))/(2*GRID_STEP)
    const dz=(heightAt(x,z+GRID_STEP)-heightAt(x,z-GRID_STEP))/(2*GRID_STEP)
    if(![h,dx,dz].every(Number.isFinite)||Math.hypot(dx,dz)>.65||(!imported&&h>230))continue
    // A regional art heuristic, not a satellite species inventory.
    const type=hash(a,b,73)<(h+datum<2400?.7:.35)?"pine":"fir"
    result.push({id:a+":"+b,x,z,h,type,size:12+hash(a,b,91)*12,
      yaw:hash(a,b,113)*Math.PI*2,width:.85+hash(a,b,131)*.3})
  }
  return result
}
export function treeLodProfile(lowPower=false){
  // Actual mesh tiers have hard caps independent of view distance.
  return lowPower?{near:110,mid:300,cross:600,far:1450,nearCap:12,midCap:48,midTriangleBudget:288000,crossCap:420,farCap:1400}:
    {near:250,mid:700,cross:1200,far:4000,nearCap:96,midCap:256,midTriangleBudget:1536000,crossCap:1400,farCap:6500}
}
function stableRank(id){
  let h=2166136261
  for(let i=0;i<id.length;i++)h=Math.imul(h^id.charCodeAt(i),16777619)
  h=Math.imul(h^(h>>>16),0x7feb352d)
  return ((h^(h>>>15))>>>0)/4294967296
}
export function treeLodPlan(trees,x,z,lowPower=false,viewFar=Infinity,middleTriangles={}){
  // The actual per-species geometry determines how many middle trees fit.
  // Unknown/unloaded variants reserve the maximum until the renderer knows
  // their actual cost, preventing a late load from exceeding the budget.
  const middleCost=type=>{
    const n=middleTriangles[type]
    return Number.isInteger(n)&&n>=0&&n<=12000?n:12000
  }
  const p=treeLodProfile(lowPower),result={near:[],mid:[],cross:[],far:[]}
  const far=Math.min(p.far,Number.isFinite(viewFar)?Math.max(0,viewFar):p.far)
  const ordered=trees.map(t=>({tree:t,d:Math.hypot(t.x-x,t.z-z)}))
    .filter(t=>t.d<=far).sort((a,b)=>a.d-b.d||a.tree.id.localeCompare(b.tree.id))
  const distant=[]
  let middleUsed=0
  for(const {tree,d} of ordered){
    if(d<=p.near&&result.near.length<p.nearCap)result.near.push(tree)
    else if(d<=p.mid&&result.mid.length<p.midCap&&middleUsed+middleCost(tree.type)<=p.midTriangleBudget){
      result.mid.push(tree);middleUsed+=middleCost(tree.type)
    }
    else if(d<=p.cross&&result.cross.length<p.crossCap)result.cross.push(tree)
    else distant.push({tree,d})
  }
  // Do not exhaust all distant instances on the nearest hillside. Stable
  // spatial sampling keeps trees represented all the way to the fog boundary.
  if(distant.length>p.farCap){
    for(const item of distant)item.rank=stableRank(item.tree.id)*(1+item.d/Math.max(1,far))
    distant.sort((a,b)=>a.rank-b.rank||a.tree.id.localeCompare(b.tree.id))
  }
  result.far=distant.slice(0,p.farCap).map(item=>item.tree)
  return result
}
