// Read-only equirectangular Earth atlas from verified cube-sphere elevation.
// The global raster is a map, not a source of walking collision.
import {EARTH_RADIUS_M,tileHeight} from "./planetary_terrain.mjs"
export const GLOBAL_LEVEL=1
export const GLOBAL_MIN_SPAN=.001
export const GLOBAL_MAX_SPAN=360
export const ARRIVAL_GEO=Object.freeze({lat:45,lon:-110})
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x))
const rad=d=>d*Math.PI/180
const deg=r=>r*180/Math.PI
export const wrapLongitude=lon=>((lon+180)%360+360)%360-180
export function globalView(lon,lat,span=360){
  const s=clamp(Number.isFinite(span)?span:360,GLOBAL_MIN_SPAN,GLOBAL_MAX_SPAN)
  const limit=90-s/4
  return {lon:wrapLongitude(Number.isFinite(lon)?lon:0),lat:clamp(Number.isFinite(lat)?lat:0,-limit,limit)||0,span:s}
}
export function globalPan(view,dx,dy,size){
  return globalView(view.lon-dx*view.span/size,view.lat+dy*view.span/size,view.span)
}
export function globalZoom(view,factor,fx=.5,fy=.5,aspect=1){
  const span=clamp(view.span*factor,GLOBAL_MIN_SPAN,GLOBAL_MAX_SPAN)
  return globalView(view.lon+(fx-.5)*(view.span-span),
    view.lat-(fy-.5)*(view.span-span)*aspect,span)
}
export function globalPoint(view,lon,lat,size,height=size){
  return {x:size/2+wrapLongitude(lon-view.lon)*size/view.span,
    y:height/2-(lat-view.lat)*size/view.span}
}
// Local X east / Z south; spherical azimuthal-equidistant inverse around
// the documented arrival anchor. Approximate geographic marker only:
// the imported local DEM uses an ellipsoidal WGS84 projection.
export function localToGeo(x,z){
  const distance=Math.hypot(x,z)
  if(distance===0)return {...ARRIVAL_GEO}
  const lat=rad(ARRIVAL_GEO.lat),lon=rad(ARRIVAL_GEO.lon)
  const a=distance/EARTH_RADIUS_M,b=Math.atan2(x,-z)
  const outLat=Math.asin(clamp(Math.sin(lat)*Math.cos(a)+Math.cos(lat)*Math.sin(a)*Math.cos(b),-1,1))
  const outLon=lon+Math.atan2(Math.sin(b)*Math.sin(a)*Math.cos(lat),
    Math.cos(a)-Math.sin(lat)*Math.sin(outLat))
  return {lat:deg(outLat),lon:wrapLongitude(deg(outLon))}
}
export function globalKeys(level=GLOBAL_LEVEL){
  const keys=[]
  for(const face of ["px","nx","py","ny","pz","nz"])
    for(let j=0;j<2**level;j++)for(let i=0;i<2**level;i++)keys.push([face,level,i,j])
  return keys
}
export function geoTilePosition(lat,lon,level=GLOBAL_LEVEL){
  const p=rad(lat),l=rad(lon)
  const x=Math.cos(p)*Math.cos(l),y=Math.cos(p)*Math.sin(l),z=Math.sin(p)
  const a=Math.abs(x),b=Math.abs(y),c=Math.abs(z)
  let face,u,v
  if(a>=b&&a>=c){face=x>=0?"px":"nx";u=(x>=0?y:-y)/a;v=z/a}
  else if(b>=c){face=y>=0?"py":"ny";u=(y>=0?-x:x)/b;v=z/b}
  else {face=z>=0?"pz":"nz";u=y/c;v=(z>=0?-x:x)/c}
  const n=2**level,s=clamp((u+1)*n/2,0,n),t=clamp((v+1)*n/2,0,n)
  const i=Math.min(n-1,Math.floor(s)),j=Math.min(n-1,Math.floor(t))
  return {key:[face,level,i,j],u:s-i,v:t-j}
}
export function buildGlobalRelief(ctx,tiles,width=720,height=360,level=GLOBAL_LEVEL){
  const image=ctx.createImageData(width,height)
  const byKey=new Map(tiles.map(t=>[t.key.join(":"),t]))
  for(let j=0;j<height;j++)for(let i=0;i<width;i++){
    const pos=geoTilePosition(90-(j+.5)*180/height,-180+(i+.5)*360/width,level)
    const tile=byKey.get(pos.key.join(":"))
    if(!tile)continue
    const h=tileHeight(tile,pos.u,pos.v)
    // Elevation colors only: negative heights are not a verified water mask.
    const color=h<0?[22,65+clamp((h+10000)/10000,0,1)*35,105+clamp((h+10000)/10000,0,1)*45]:
      h<1000?[56+h*.045,105+h*.026,67+h*.018]:
      h<3000?[101+(h-1000)*.025,131-(h-1000)*.014,85+(h-1000)*.012]:
      [151+clamp((h-3000)/4000,0,1)*90,103+clamp((h-3000)/4000,0,1)*125,109+clamp((h-3000)/4000,0,1)*116]
    image.data.set([...color,255],(j*width+i)*4)
  }
  ctx.putImageData(image,0,0)
}


// Inverse of the arrival-local spherical projection (atlas only).
export function geoToLocal(lat,lon){
  const p=rad(lat),p0=rad(ARRIVAL_GEO.lat),dl=rad(wrapLongitude(lon-ARRIVAL_GEO.lon))
  const east=Math.sin(dl)*Math.cos(p)
  const north=Math.cos(p0)*Math.sin(p)-Math.sin(p0)*Math.cos(p)*Math.cos(dl)
  const dot=Math.sin(p0)*Math.sin(p)+Math.cos(p0)*Math.cos(p)*Math.cos(dl)
  const d=Math.atan2(Math.hypot(east,north),dot)*EARTH_RADIUS_M
  const bearing=Math.atan2(east,north)
  return {x:d*Math.sin(bearing),z:-d*Math.cos(bearing)}
}

export function localGeoBounds(half){
  const points=[]
  for(const x of [-half,0,half])for(const z of [-half,0,half])points.push(localToGeo(x,z))
  return {west:Math.min(...points.map(p=>p.lon)),east:Math.max(...points.map(p=>p.lon)),
    south:Math.min(...points.map(p=>p.lat)),north:Math.max(...points.map(p=>p.lat))}
}

export const WORLD_BOUNDS=Object.freeze({west:-180,east:180,south:-90,north:90})

// Crop before drawing, rather than scaling the whole globe to an enormous
// destination rectangle at close zoom. Wrap across the antimeridian.
export function geographicRasterRects(view,bounds,width,height,sourceWidth,sourceHeight){
  const scale=width/view.span,rects=[]
  for(const wrap of [-360,0,360]){
    const left=width/2+(bounds.west+wrap-view.lon)*scale
    const top=height/2-(bounds.north-view.lat)*scale
    const w=(bounds.east-bounds.west)*scale,h=(bounds.north-bounds.south)*scale
    const x=Math.max(0,left),y=Math.max(0,top)
    const right=Math.min(width,left+w),bottom=Math.min(height,top+h)
    if(right<=x||bottom<=y)continue
    rects.push({sx:(x-left)/w*sourceWidth,sy:(y-top)/h*sourceHeight,
      sw:(right-x)/w*sourceWidth,sh:(bottom-y)/h*sourceHeight,
      x,y,w:right-x,h:bottom-y})
  }
  return rects
}

// Reproject the existing local raster once; outside verified coverage is
// transparent. The local and coarse layers share geographic coordinates.
export function geographicLocalRelief(source,ctx,half,side=320){
  const bounds=localGeoBounds(half)
  const input=source.getImageData(0,0,side,side).data
  const out=ctx.createImageData(side,side)
  for(let j=0;j<side;j++)for(let i=0;i<side;i++){
    const lon=bounds.west+(i+.5)/side*(bounds.east-bounds.west)
    const lat=bounds.north-(j+.5)/side*(bounds.north-bounds.south)
    const {x,z}=geoToLocal(lat,lon)
    if(Math.abs(x)>=half||Math.abs(z)>=half)continue
    const a=Math.floor((x+half)/(2*half)*side),b=Math.floor((z+half)/(2*half)*side)
    const k=(b*side+a)*4
    out.data.set(input.subarray(k,k+4),(j*side+i)*4)
  }
  ctx.putImageData(out,0,0)
  return bounds
}
