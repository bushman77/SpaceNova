// Local collision for the commissioned single-level static EQG profile.
// Same support band, slope and conservative swept-box rules as CompiledSurface.
const CELL=4,NEAR=256.30,COARSE=64,HALF=8000,RADIUS=.30,HEIGHT=1.8,VERTICAL=10000
const MAX_REFS=3000000
// Float32 stores a 20 cm slab slightly above 0.2. Match the server tolerance.
const STEP_LIMIT=0.2+1e-6
function preferred(y,best){
  if(best===null)return true
  if(Math.abs(y)<=STEP_LIMIT&&Math.abs(best)<=STEP_LIMIT)return y>best
  return Math.abs(y)<Math.abs(best)||(Math.abs(y)===Math.abs(best)&&y>best)
}
function intersects(points,planes){
  for(const [axis,bound,sign] of planes){
    if(!points.length)return false
    const next=[]
    let prior=points[points.length-1]
    for(const point of points){
      const a=(prior[axis]-bound)*sign,b=(point[axis]-bound)*sign
      if((a>=0)!==(b>=0)){
        const t=a/(a-b)
        next.push(prior.map((v,i)=>v+t*(point[i]-v)))
      }
      if(b>=0)next.push(point)
      prior=point
    }
    points=next
  }
  return points.length>0
}
export function createLocalCollision(mesh){
  const cells=new Map(),coarse=new Map()
  const {positions,indices,triangleFlags}=mesh
  function triangle(t){
    const a=indices[t*3]*3,b=indices[t*3+1]*3,c=indices[t*3+2]*3
    const ax=positions[a],ay=positions[a+1],az=positions[a+2],bx=positions[b],by=positions[b+1],bz=positions[b+2],cx=positions[c],cy=positions[c+1],cz=positions[c+2]
    const minX=Math.min(ax,bx,cx),maxX=Math.max(ax,bx,cx),minZ=Math.min(az,bz,cz),maxZ=Math.max(az,bz,cz),minY=Math.min(ay,by,cy),maxY=Math.max(ay,by,cy)
    const ux=bx-ax,uy=by-ay,uz=bz-az,vx=cx-ax,vy=cy-ay,vz=cz-az
    const det=ux*vz-uz*vx,nx=uy*vz-uz*vy,nz=ux*vy-uy*vx
    const support=Math.abs(det)>1e-8&&nx*nx+nz*nz<=.64*det*det
    const tree=t>=mesh.treeStart?mesh.trees[Math.floor((t-mesh.treeStart)/16)]:null
    return {tree,minX,maxX,minZ,maxZ,minY,maxY,ax,ay,az,ux,uy,uz,vx,vy,vz,det,support}
  }
  function insert(grid,key,value){
    let cell=grid.get(key);if(!cell){cell=[];grid.set(key,cell)}
    cell.push(value)
  }
  let refs=0
  for(let t=0;t<triangleFlags.length;t++){
    if(triangleFlags[t]!==65536)continue
    const q=triangle(t),{minX,maxX,minZ,maxZ,minY,maxY}=q
    if(maxX< -HALF-RADIUS||minX>HALF+RADIUS||maxZ< -HALF-RADIUS||minZ>HALF+RADIUS)continue
    // Store triangle IDs, not duplicate triangle objects, for regional cells.
    const x0=Math.floor(Math.max(-HALF-RADIUS,minX)/COARSE),x1=Math.floor(Math.min(HALF+RADIUS,maxX)/COARSE)
    const z0=Math.floor(Math.max(-HALF-RADIUS,minZ)/COARSE),z1=Math.floor(Math.min(HALF+RADIUS,maxZ)/COARSE)
    refs+=(x1-x0+1)*(z1-z0+1)
    if(refs>MAX_REFS)throw Error("Regional collision index reference budget exceeded")
    for(let z=z0;z<=z1;z++)for(let x=x0;x<=x1;x++)insert(coarse,x+","+z,t)
    if(maxX< -NEAR||minX>NEAR||maxZ< -NEAR||minZ>NEAR||maxY< -VERTICAL||minY>VERTICAL+2)continue
    for(let z=Math.floor(Math.max(-NEAR,minZ)/CELL);z<=Math.floor(Math.min(NEAR,maxZ)/CELL);z++){
      for(let x=Math.floor(Math.max(-NEAR,minX)/CELL);x<=Math.floor(Math.min(NEAR,maxX)/CELL);x++){
        insert(cells,x+","+z,q)
      }
    }
  }
  for(const [key,ids] of coarse)coarse.set(key,Uint32Array.from(ids))
  // A moving plot samples 121 points, usually in the same few regional
  // cells. Reuse decoded faces while retaining each tree's live hidden flag.
  const recent=new Map()
  function* decode(ids){for(const id of ids)yield triangle(id)}
  function regional(key){
    if(recent.has(key))return recent.get(key)
    const ids=coarse.get(key)
    if(!ids)return []
    if(ids.length>4096)return decode(ids)
    const faces=Array.from(ids,triangle)
    if(recent.size>=8)recent.delete(recent.keys().next().value)
    recent.set(key,faces)
    return faces
  }
  function* candidates(a,b,c,d){
    const near=a>=-NEAR&&b<=NEAR&&c>=-NEAR&&d<=NEAR
    const size=near?CELL:COARSE
    for(let iz=Math.floor(c/size);iz<=Math.floor(d/size);iz++){
      for(let ix=Math.floor(a/size);ix<=Math.floor(b/size);ix++){
        const key=ix+","+iz
        yield* (near?cells.get(key)||[]:regional(key))
      }
    }
  }
  function ground(x,z){
    if(!Number.isFinite(x)||!Number.isFinite(z)||Math.abs(x)>HALF||Math.abs(z)>HALF)return null
    let best=null
    for(const q of candidates(x,x,z,z)){
      if(!q.support||x<q.minX-1e-7||x>q.maxX+1e-7||z<q.minZ-1e-7||z>q.maxZ+1e-7)continue
      const dx=x-q.ax,dz=z-q.az,u=(dx*q.vz-dz*q.vx)/q.det,v=(q.ux*dz-q.uz*dx)/q.det
      const y=q.ay+u*q.uy+v*q.vy
      if(u>=-1e-7&&v>=-1e-7&&u+v<=1.0000001&&Math.abs(y)<=VERTICAL&&preferred(y,best))best=y
    }
    return best
  }
  function clear(x,z,nx,nz,y,ny){
    const a=Math.min(x,nx)-RADIUS,b=Math.max(x,nx)+RADIUS,c=Math.min(z,nz)-RADIUS,d=Math.max(z,nz)+RADIUS
    const low=Math.min(y,ny)+.22,high=Math.max(y,ny)+HEIGHT
    return clearBox(a,b,c,d,low,high)
  }
  function clearBox(a,b,c,d,low,high,clearing=false){
    for(const q of candidates(a,b,c,d)){
          if(q.tree&&(clearing||q.tree.hidden))continue
          const floor=q.support?low+.25:low
          if(q.maxX>=a&&q.minX<=b&&q.maxZ>=c&&q.minZ<=d&&q.maxY>=floor&&q.minY<=high&&
            intersects([[q.ax,q.ay,q.az],[q.ax+q.ux,q.ay+q.uy,q.az+q.uz],[q.ax+q.vx,q.ay+q.vy,q.az+q.vz]],
              [[0,a,1],[0,b,-1],[1,floor,1],[1,high,-1],[2,c,1],[2,d,-1]]))return false
    }
    return true
  }
  function step(x,z,nx,nz){
    const y=ground(x,z),ny=ground(nx,nz)
    return y!==null&&ny!==null&&Math.abs(ny-y)<=STEP_LIMIT&&clear(x,z,nx,nz,y,ny)?ny:null
  }
  return {ground,step,clearBox}
}

// Integrate each display frame using its elapsed time, never using server
// snapshot cadence. Substeps cap displacement; slide along one clear axis.
export function advanceLocalPose(pose,axes,seconds,world,record=()=>{}){
  const dt=Math.max(0,Math.min(.05,seconds||0))
  const mag=Math.max(1,Math.hypot(axes.forward,axes.strafe))
  const yaw=wrap(pose.yaw+axes.turn*1.8*dt)
  const dx=(Math.sin(yaw)*axes.forward+Math.cos(yaw)*axes.strafe)*3.6*dt/mag
  const dz=(-Math.cos(yaw)*axes.forward+Math.sin(yaw)*axes.strafe)*3.6*dt/mag
  let {x,z,y}=pose
  if(dx!==0||dz!==0){
    const count=Math.max(1,Math.ceil(Math.hypot(dx,dz)/.18))
    for(let i=0;i<count;i++){
      const a=dx/count,b=dz/count
      const candidates=[[x+a,z+b]]
      if(a!==0&&b!==0)candidates.push(...(Math.abs(a)>=Math.abs(b)?[[x+a,z],[x,z+b]]:[[x,z+b],[x+a,z]]))
      for(const [nx,nz] of candidates){
        const ny=world.step(x,z,nx,nz,y)
        if(ny!==null){x=nx;z=nz;y=ny;record(x,z);break}
      }
    }
  }
  return {...pose,x,z,y,yaw}
}
export const wrap=n=>Math.atan2(Math.sin(n),Math.cos(n))
