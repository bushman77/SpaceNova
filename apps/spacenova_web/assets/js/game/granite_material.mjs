import * as THREE from "three"

// Shared, tileable ashlar. Store pixels once, and let each installed
// snapshot own its GPU textures so clearing a zone can release them.
const N=512
let pixels
function granitePixels(){
  const color=new Uint8Array(N*N*4),height=new Uint8Array(N*N)
  let seed=1249
  const rand=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
  const noise=Float32Array.from({length:N*N},()=>rand()-.5)
  const at=(x,y)=>noise[(y&511)*N+(x&511)]
  function grain(x,y){
    const i=Math.floor(x),j=Math.floor(y),u=x-i,v=y-j
    return (1-v)*((1-u)*at(i,j)+u*at(i+1,j))+v*((1-u)*at(i,j+1)+u*at(i+1,j+1))
  }
  for(let y=0;y<N;y++)for(let x=0;x<N;x++){
    const k=y*N+x
    const row=Math.floor(y*6/N),u=x*3/N+(row%2)*.5,v=y*6/N
    const rock=at(Math.floor(u)%3,row)
    const chip=grain(x/4,y/4),crystal=grain(x/2,y/2),fine=noise[k]
    const edge=Math.min(Math.abs(u-Math.round(u))*N/3,Math.abs(v-Math.round(v))*N/6)+chip*2+fine
    const bevel=Math.min(1,Math.max(0,(edge-1.4)/3))
    const warm=grain(x/32,y/32)+rock*.6
    const fleck=crystal<-.29?-46:crystal>.26?43:0
    const stone=154+rock*26+warm*19+grain(x/8,y/8)*35+chip*31+fine*47+fleck
    const shade=(76+fine*25)*(1-bevel)+stone*bevel
    color[4*k]=Math.min(255,shade+6+warm*14)
    color[4*k+1]=Math.min(255,shade+3)
    color[4*k+2]=Math.min(255,shade-2-warm*11)
    color[4*k+3]=255
    height[k]=48+bevel*143+chip*24+fine*19
  }
  return {color,height}
}

export function graniteMaterial(){
  pixels??=granitePixels()
  function texture(data,format){
    const t=new THREE.DataTexture(data,N,N,format)
    t.wrapS=t.wrapT=THREE.RepeatWrapping
    t.magFilter=THREE.LinearFilter
    t.minFilter=THREE.LinearMipmapLinearFilter
    t.generateMipmaps=true
    t.anisotropy=4
    t.needsUpdate=true
    return t
  }
  const map=texture(pixels.color,THREE.RGBAFormat)
  map.colorSpace=THREE.SRGBColorSpace
  return new THREE.MeshStandardMaterial({map,bumpMap:texture(pixels.height,THREE.RedFormat),
    bumpScale:.018,roughness:.86,flatShading:true})
}

// Project by face, in metres, across separate piers, lintels and steps.
export function mapGranite(g,x=0,y=0,z=0){
  const {position:p,normal:n}=g.attributes
  const uv=new THREE.BufferAttribute(new Float32Array(p.count*2),2)
  for(let i=0;i<p.count;i++){
    const a=Math.abs(n.getX(i)),b=Math.abs(n.getY(i)),c=Math.abs(n.getZ(i))
    const top=b>=a&&b>=c
    const u=!top&&a>c?p.getZ(i)+z:p.getX(i)+x
    uv.setXY(i,(u+1)/2,top?(p.getZ(i)+z+1)/2:(p.getY(i)+y)/2.4)
  }
  g.setAttribute("uv",uv)
  return g
}
