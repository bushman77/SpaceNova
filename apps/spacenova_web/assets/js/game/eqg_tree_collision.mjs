// Compatibility adapter for the exact published AI3D Gateway archive.
// Its vegetation consists of pairs of crossed, double-sided 1.08 m source
// planes, scaled per tree. Do not infer colliders in arbitrary EQG archives.
export const GATEWAY_TREE_SHA="a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"
export const TREE_COLLISION_PROFILE="gateway-crossed-trunks-v1"
const EPS=.012,MAX_TREES=10000
const near=(a,b)=>Math.abs(a-b)<=EPS
const equal=(a,b)=>a.every((v,i)=>near(v,b[i]))
function quad(mesh,t){
  const {positions,indices,triangleFlags}=mesh
  const points=(from)=>{
    const out=[]
    for(let i=from*3;i<(from+2)*3;i++){
      const k=indices[i]*3,p=[positions[k],positions[k+1],positions[k+2]]
      if(!p.every(Number.isFinite))return []
      if(!out.some(q=>equal(p,q)))out.push(p)
    }
    return out
  }
  for(let i=t;i<t+4;i++)if(triangleFlags[i]!==65537)return null
  const front=points(t),back=points(t+2)
  if(front.length!==4||back.length!==4||!front.every(p=>back.some(q=>equal(p,q))))return null
  const low=Math.min(...front.map(p=>p[1])),high=Math.max(...front.map(p=>p[1])),height=high-low
  // AI3D regionalTrees produces sizes 12..24, then scales 1.08 planes.
  if(height<12.96-EPS||height>25.92+EPS)return null
  const bottom=front.filter(p=>near(p[1],low)),top=front.filter(p=>near(p[1],high))
  if(bottom.length!==2||top.length!==2||!bottom.every(p=>top.some(q=>near(p[0],q[0])&&near(p[2],q[2]))))return null
  const dx=bottom[1][0]-bottom[0][0],dz=bottom[1][2]-bottom[0][2],width=Math.hypot(dx,dz)
  if(width<height*.85-EPS||width>height*1.15+EPS)return null
  return {x:(bottom[0][0]+bottom[1][0])/2,z:(bottom[0][2]+bottom[1][2])/2,low,high,height,width,dx:dx/width,dz:dz/width}
}
export function detectCrossedTrees(mesh){
  const trees=[]
  for(const group of mesh.groups??[]){
    if(mesh.materials?.[group.materialIndex]?.shader!=="Chroma_MaxC1.fx")continue
    const start=group.start/3,end=(group.start+group.count)/3
    for(let t=start;t+8<=end;){
      const a=quad(mesh,t),b=quad(mesh,t+4)
      if(a&&b&&near(a.x,b.x)&&near(a.z,b.z)&&near(a.low,b.low)&&near(a.high,b.high)&&
          near(a.width,b.width)&&Math.abs(a.dx*b.dx+a.dz*b.dz)<.005){
        const height=(a.height+b.height)/2
        trees.push({indexStart:t*3,x:(a.x+b.x)/2,z:(a.z+b.z)/2,y:(a.low+b.low)/2+height*(.04/1.08),
          radius:Math.max(.35,Math.min(.70,height*.025))})
        if(trees.length>MAX_TREES)throw Error("Tree collision budget exceeded")
        t+=8
      }else t++
    }
  }
  return trees
}
export function withGatewayTreeCollision(mesh,sha){
  if(sha!==GATEWAY_TREE_SHA)return {mesh,treeCount:0}
  const trees=detectCrossedTrees(mesh)
  if(!trees.length)throw Error("Gateway vegetation profile did not match any trees")
  // Vertical octagonal walls, extending slightly below the root, without a
  // horizontal cap that could mistakenly become a walkable support surface.
  const positions=new Float32Array(mesh.positions.length+trees.length*16*3)
  const indices=new Uint32Array(mesh.indices.length+trees.length*16*3)
  const triangleFlags=new Uint32Array(mesh.triangleFlags.length+trees.length*16)
  positions.set(mesh.positions);indices.set(mesh.indices);triangleFlags.set(mesh.triangleFlags)
  let v=mesh.positions.length/3,i=mesh.indices.length
  for(const tree of trees){
    for(let k=0;k<8;k++){
      const a=k*Math.PI/4,x=tree.x+tree.radius*Math.cos(a),z=tree.z+tree.radius*Math.sin(a)
      positions.set([x,tree.y-.5,z,x,tree.y+3,z],(v+k*2)*3)
    }
    for(let k=0;k<8;k++){
      const a=v+k*2,b=v+((k+1)%8)*2
      indices.set([a,b,a+1,b,b+1,a+1],i);i+=6
    }
    v+=16
  }
  triangleFlags.fill(65536,mesh.triangleFlags.length)
  return {trees,mesh:{...mesh,trees,treeStart:mesh.triangleFlags.length,positions,indices,triangleFlags,vertexCount:positions.length/3,triangleCount:triangleFlags.length},treeCount:trees.length}
}

// Every crossed tree owns eight consecutive triangles. Degenerate only
// those triangles in the runtime index, keeping an untouched copy to regrow.
export function gatewayClearing(trees,attribute){
  const cells=new Map(),original=new Map()
  for(const tree of trees||[]){
    const key=Math.floor(tree.x/64)+","+Math.floor(tree.z/64)
    if(!cells.has(key))cells.set(key,[])
    cells.get(key).push(tree)
  }
  let cleared=new Set()
  return areas=>{
    const next=new Set()
    for(const b of areas){
      // Include trunks whose centres fall just outside the occupied cell.
      for(let i=Math.floor((b.min_x-1)/64);i<=Math.floor((b.max_x+1)/64);i++){
        for(let j=Math.floor((b.min_z-1)/64);j<=Math.floor((b.max_z+1)/64);j++){
          for(const tree of cells.get(i+","+j)||[]){
            const dx=Math.max(0,b.min_x-tree.x,tree.x-b.max_x)
            const dz=Math.max(0,b.min_z-tree.z,tree.z-b.max_z)
            if(dx*dx+dz*dz<=(tree.radius+.001)**2)next.add(tree)
          }
        }
      }
    }
    for(const tree of new Set([...cleared,...next])){
      const start=tree.indexStart,hidden=next.has(tree)
      if(hidden===!!tree.hidden)continue
      tree.hidden=hidden
      if(hidden){
        original.set(start,attribute.array.slice(start,start+24))
        attribute.array.fill(attribute.array[start],start,start+24)
      }else{
        attribute.array.set(original.get(start),start)
        original.delete(start)
      }
      attribute.needsUpdate=true
    }
    cleared=next
  }
}
