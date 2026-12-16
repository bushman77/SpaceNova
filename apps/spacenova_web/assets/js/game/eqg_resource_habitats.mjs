// Local commissioning adapter for the known AI3D regional archive.
// Its first two materials are the grass and rock terrain layers. This is
// an ecological proxy from authored geometry, not a geological deposit map.
import {detectCrossedTrees,GATEWAY_TREE_SHA} from "./eqg_tree_collision.mjs"
const CELL=48,HALF=8000,STARTER=25
function cell(x,z){return [Math.floor(x/CELL),Math.floor(z/CELL)]}
function hash(x,z,s){
  let h=Math.imul(x,73856093)^Math.imul(z,19349663)^Math.imul(s,83492791)
  h=Math.imul(h^(h>>>16),0x45d9f3b);h=Math.imul(h^(h>>>16),0x45d9f3b)
  return (h^(h>>>16))>>>0
}
const round=n=>Math.round(n*100)/100
export function buildGatewayHabitats(mesh,sha){
  if(sha!==GATEWAY_TREE_SHA)throw Error("Habitats require the known Gateway archive")
  if(mesh.materials?.[0]?.shader!=="Opaque_MaxCB1.fx"||mesh.materials?.[1]?.shader!=="Opaque_MaxCB1.fx")
    throw Error("Gateway terrain material profile mismatch")
  const plants=new Map(),rocks=new Map(),branches=new Map()
  const trees=detectCrossedTrees(mesh)
  if(!trees.length)throw Error("Gateway vegetation profile missing")
  function offer(map,item,x,z,score){
    x=round(x);z=round(z)
    if(!Number.isFinite(x)||!Number.isFinite(z)||Math.abs(x)>=HALF||Math.abs(z)>=HALF||Math.max(Math.abs(x),Math.abs(z))<STARTER)return
    const [cx,cz]=cell(x,z),key=cx+","+cz
    const id="hab-v1-"+item+"-"+cx+"_"+cz
    const old=map.get(key)
    if(!old||score<old.score)map.set(key,{id,item,x,z,score})
  }
  for(const group of mesh.groups??[]){
    const kind=group.materialIndex
    if(kind!==0&&kind!==1)continue
    for(let t=group.start/3;t<(group.start+group.count)/3;t++){
      if(mesh.triangleFlags[t]!==65536)continue
      const points=[]
      for(let k=0;k<3;k++){
        const i=mesh.indices[t*3+k]*3
        points.push([mesh.positions[i],mesh.positions[i+1],mesh.positions[i+2]])
      }
      const [a,b,c]=points,u=b.map((v,i)=>v-a[i]),v=c.map((n,i)=>n-a[i])
      const det=u[0]*v[2]-u[2]*v[0]
      if(Math.abs(det)<1e-8)continue
      const slope=Math.hypot(u[1]*v[2]-u[2]*v[1],u[0]*v[1]-u[1]*v[0])/Math.abs(det)
      const x=(a[0]+b[0]+c[0])/3,z=(a[2]+b[2]+c[2])/3
      const score=hash(Math.round(x*100),Math.round(z*100),kind+17)
      // Select only reasonably walkable sites, keeping steep cliffs clear.
      if(kind===0&&slope<=.45)offer(plants,"plant_fibre",x,z,score)
      if(kind===1&&slope<=.72)offer(rocks,"granite",x,z,score)
    }
  }
  for(const tree of trees){
    const h=hash(Math.round(tree.x*100),Math.round(tree.z*100),41)
    const angle=(h%360)*Math.PI/180
    // A fallen branch lies beside, not inside, the trunk collider.
    offer(branches,"branch",tree.x+2.5*Math.cos(angle),tree.z+2.5*Math.sin(angle),h)
  }
  const nodes=[...plants.values(),...rocks.values(),...branches.values()]
    .map(({score,...node})=>node).sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0)
  if(!plants.size||!rocks.size||!branches.size||nodes.length>240000)throw Error("Unexpected habitat distribution")
  return {schema:"spacenova.resource_habitats.v1",archive_sha256:sha,cell_m:CELL,nodes}
}
