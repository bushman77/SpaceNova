// Local camera-only geometry. Server movement remains authoritative.
export function parseGatewayCameraCollision(text,contract) {
  if (!contract?.walkable || typeof text !== "string" || text.length > 1000000) return null
  const rows=text.trim().split(/\r?\n/)
  if(rows.shift()!==(contract.automatic?"ai3d_gateway_v3\t":"ai3d_gateway_v2\t")+contract.digest || rows.length>9012)return null
  const footprints=new Set(), counts=new Map(), rects=[]
  for(const row of rows){
    const fields=row.split("\t"), wall=fields[0]==="wall"
    if(contract.automatic && fields[0]==="door")continue
    const [id,...values]=wall?fields.slice(1):fields
    const bounds=contract.bounds[id]
    if(!bounds || values.length!==4 || values.some(v=>!v.trim()))return null
    const [x0,z0,x1,z1]=values.map(Number)
    if(![x0,z0,x1,z1].every(Number.isFinite)||x0>=x1||z0>=z1)return null
    // Server bounds are X/Z; contract bounds are Blender X/Y.
    const [minX,minZ,maxX,maxZ]=[bounds[0],-bounds[3],bounds[2],-bounds[1]]
    if(!wall){
      if(footprints.has(id) || [x0,z0,x1,z1].some((v,i)=>
        Math.abs(v-[minX,minZ,maxX,maxZ][i])>1e-6))return null
      footprints.add(id)
    }else{
      if(x0<minX-.16||z0<minZ-.16||x1>maxX+.16||z1>maxZ+.16)return null
      const count=(counts.get(id)||0)+1
      if(count>1500)return null
      counts.set(id,count)
      rects.push([x0,z0,x1,z1])
    }
  }
  if(footprints.size!==6||counts.size!==6)return null
  return rects
}

export function gatewayCameraSegmentClear(rects,x0,z0,x1,z1) {
  const radius=.30
  const lowX=Math.min(x0,x1)-radius,highX=Math.max(x0,x1)+radius
  const lowZ=Math.min(z0,z1)-radius,highZ=Math.max(z0,z1)+radius
  const interval=(origin,delta,low,high)=>{
    if(delta===0)return origin>=low&&origin<=high?[0,1]:null
    const a=(low-origin)/delta,b=(high-origin)/delta
    return [Math.min(a,b),Math.max(a,b)]
  }
  return rects.every(([a,b,c,d])=>{
    if(c<lowX||a>highX||d<lowZ||b>highZ)return true
    const x=interval(x0,x1-x0,a-radius,c+radius)
    const z=interval(z0,z1-z0,b-radius,d+radius)
    return !x||!z||Math.max(0,x[0],z[0])>Math.min(1,x[1],z[1])
  })
}
