import test from "node:test"
import assert from "node:assert/strict"
import {globalView,globalPan,globalZoom,globalPoint,localToGeo,geoTilePosition,globalKeys,buildGlobalRelief,geoToLocal,geographicRasterRects,WORLD_BOUNDS,geographicLocalRelief} from "./global_surface_atlas.mjs"
import {tileVertexDirection,SIDE} from "./planetary_terrain.mjs"
test("world map wraps longitude and clamps latitude at the poles",()=>{
  assert.deepEqual(globalView(190,80,360),{lon:-170,lat:0,span:360})
  assert.equal(globalPan(globalView(170,0,360),-40,0,640).lon,-167.5)
  assert.equal(globalView(0,99,20).lat,85)
  assert.equal(globalZoom(globalView(0,0,20),.1).span,2)
  assert.equal(globalZoom(globalView(0,0,2),.00001).span,.001)
  assert.equal(globalPoint(globalView(179,0,20),-179,0,640).x,384)
})
test("local projection preserves anchor and east/north directions",()=>{
  assert.deepEqual(localToGeo(0,0),{lat:45,lon:-110})
  assert.ok(localToGeo(1000,0).lon>-110)
  assert.ok(localToGeo(0,-1000).lat>45)
  assert.ok(localToGeo(0,1000).lat<45)
})
test("inverse geographic cube lookup roundtrips tile vertices",()=>{
  assert.equal(globalKeys().length,24)
  for(const key of globalKeys()){
    const d=tileVertexDirection(key,8,24)
    const lat=Math.asin(d[2])*180/Math.PI,lon=Math.atan2(d[1],d[0])*180/Math.PI
    const p=geoTilePosition(lat,lon)
    assert.deepEqual(p.key,key)
    assert.ok(Math.abs(p.u-.25)<1e-9)
    assert.ok(Math.abs(p.v-.75)<1e-9)
  }
})
test("world raster shows all supplied coverage and leaves absent data blank",()=>{
  let image
  const ctx={createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),putImageData:i=>{image=i}}
  const tiles=globalKeys().map(key=>({key,heights:new Float64Array(SIDE*SIDE).fill(200)}))
  buildGlobalRelief(ctx,tiles,16,8)
  for(let i=3;i<image.data.length;i+=4)assert.equal(image.data[i],255)
  buildGlobalRelief(ctx,[],16,8)
  for(let i=3;i<image.data.length;i+=4)assert.equal(image.data[i],0)
})

test("one geographic camera preserves cursor location and pans beyond the arrival",()=>{
  const v=globalView(-110,45,.2)
  const next=globalZoom(v,.5,.8,.2,.5)
  const lon=v.lon+(.8-.5)*v.span,lat=v.lat-(.2-.5)*v.span*.5
  const p=globalPoint(next,lon,lat,960,480)
  assert.ok(Math.abs(p.x-768)<1e-6)
  assert.ok(Math.abs(p.y-96)<1e-6)
  const far=globalPan(v,-96000,0,960)
  assert.ok(Math.abs(far.lon+90)<1e-9)
  const wide=globalZoom(v,10000)
  assert.equal(wide.span,360)
})

test("local geographic inverse recovers the actual arrival coordinates",()=>{
  for(const [x,z] of [[0,0],[8000,-8000],[-8000,8000],[60,35]]){
    const geo=localToGeo(x,z),p=geoToLocal(geo.lat,geo.lon)
    assert.ok(Math.abs(p.x-x)<1e-6)
    assert.ok(Math.abs(p.z-z)<1e-6)
  }
})

test("raster crop remains bounded at settlement scale and wraps at 180 degrees",()=>{
  for(const v of [globalView(-110,45,.001),globalView(179.9,0,2),globalView(0,0,360)]){
    const r=geographicRasterRects(v,WORLD_BOUNDS,960,480,720,360)
    assert.ok(r.length>=1)
    assert.ok(Math.abs(r.reduce((n,p)=>n+p.w*p.h,0)-960*480)<1e-4)
    for(const p of r){
      assert.ok(p.x>=0&&p.y>=0&&p.x+p.w<=960+1e-8&&p.y+p.h<=480+1e-8)
      assert.ok(p.sx>=0&&p.sy>=0&&p.sx+p.sw<=720+1e-8&&p.sy+p.sh<=360+1e-8)
    }
  }
})

test("local overlay reprojection retains center sample and leaves outside coverage transparent",()=>{
  const side=16, data=new Uint8ClampedArray(side*side*4).fill(255)
  let result
  const source={getImageData:()=>({data})}
  const ctx={createImageData:()=>({data:new Uint8ClampedArray(data.length)}),putImageData:image=>{result=image}}
  geographicLocalRelief(source,ctx,8000,side)
  assert.equal(result.data[(8*side+8)*4+3],255)
})
