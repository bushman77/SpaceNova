// Build a development collision index from the exact compiled EQG triangles.
// No Earth-specific sampling, procedural reconstruction, or publication.
export const CELL=64
const MAX_REFS=3000000,MAX_CELLS=262144,MAX_COORD=1000000
export function compileCollision(mesh,archiveSha){
  if(!/^[0-9a-f]{64}$/.test(archiveSha))throw Error("Invalid archive hash")
  const {positions,indices,triangleFlags}=mesh
  if(indices.length!==triangleFlags.length*3)throw Error("Invalid triangle data")
  let minX=Infinity,maxX=-Infinity,minZ=Infinity,maxZ=-Infinity,solid=0
  function points(t){
    const p=[]
    for(let k=0;k<3;k++){
      const i=indices[t*3+k]*3
      for(let j=0;j<3;j++){
        const v=positions[i+j]
        if(!Number.isFinite(v)||Math.abs(v)>MAX_COORD)throw Error("Collision coordinate outside limit")
        p.push(v)
      }
    }
    return p
  }
  function extent(p){return [Math.floor(Math.min(p[0],p[3],p[6])/CELL),Math.floor(Math.max(p[0],p[3],p[6])/CELL),Math.floor(Math.min(p[2],p[5],p[8])/CELL),Math.floor(Math.max(p[2],p[5],p[8])/CELL)]}
  for(let t=0;t<triangleFlags.length;t++){
    if(triangleFlags[t]!==65536)continue
    const [a,b,c,d]=extent(points(t));minX=Math.min(minX,a);maxX=Math.max(maxX,b);minZ=Math.min(minZ,c);maxZ=Math.max(maxZ,d);solid++
  }
  const nx=maxX-minX+1,nz=maxZ-minZ+1,n=nx*nz
  if(!solid||!Number.isSafeInteger(n)||nx>512||nz>512||n>MAX_CELLS)throw Error("Collision grid outside limits")
  const cells=Array.from({length:n},()=>[]);let refs=0
  for(let t=0;t<triangleFlags.length;t++){
    if(triangleFlags[t]!==65536)continue
    const [a,b,c,d]=extent(points(t))
    const count=(b-a+1)*(d-c+1)
    refs+=count;if(refs>MAX_REFS)throw Error("Collision index reference budget exceeded")
    for(let z=c;z<=d;z++)for(let x=a;x<=b;x++)cells[(z-minZ)*nx+x-minX].push(t)
  }
  const header=60,table=4*(n+1),out=new Uint8Array(header+table+refs*36),v=new DataView(out.buffer)
  out.set(new TextEncoder().encode("SNC1"));v.setUint32(4,CELL,true);v.setInt32(8,minX,true);v.setInt32(12,minZ,true)
  v.setUint32(16,nx,true);v.setUint32(20,nz,true);v.setUint32(24,refs,true)
  for(let i=0;i<32;i++)out[28+i]=parseInt(archiveSha.slice(2*i,2*i+2),16)
  let offset=0
  for(let i=0;i<n;i++){
    v.setUint32(header+i*4,offset,true)
    for(const t of cells[i]){
      const p=points(t),start=header+table+offset*36
      for(let k=0;k<9;k++)v.setFloat32(start+k*4,p[k],true)
      offset++
    }
  }
  v.setUint32(header+n*4,offset,true)
  return {bytes:out,solidTriangles:solid,cellReferences:refs,cells:n}
}
