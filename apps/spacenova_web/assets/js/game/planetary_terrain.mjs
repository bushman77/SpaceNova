// Coarse Earth visual terrain contract. Matches Core.World.PlanetaryTerrain.
// EGM2008 is temporarily treated as radial offset for visualization ONLY.
// Never use these meshes for authoritative ground movement.
export const EARTH_RADIUS_M = 6371000
export const SIDE = 33
export const TILE_BYTES = SIDE * SIDE * 4
const NODATA = -2147483648
const FACES = ["px", "nx", "py", "ny", "pz", "nz"]
const INTERVALS = SIDE - 1

export function validTileKey(key) {
  if (!Array.isArray(key) || key.length !== 4) return false
  const [face, level, i, j] = key
  return FACES.includes(face) && Number.isInteger(level) && level >= 0 && level <= 5 &&
    Number.isInteger(i) && Number.isInteger(j) && i >= 0 && j >= 0 &&
    i < 2 ** level && j < 2 ** level
}

function direction(face, u, v) {
  switch (face) {
    case "px": return [1, u, v]
    case "nx": return [-1, -u, v]
    case "py": return [-u, 1, v]
    case "ny": return [u, -1, v]
    case "pz": return [-v, u, 1]
    case "nz": return [v, u, -1]
    default: throw new Error("invalid cube face")
  }
}

const dot = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2]
const cross = (a, b) => [
  a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0]
]
const scale = (v, n) => v.map(x => x*n)
const unit = v => scale(v, 1/Math.hypot(...v))
const subtract = (a, b) => a.map((x, i) => x-b[i])

export function tileVertexDirection(key, i, j) {
  if (!validTileKey(key) || !Number.isInteger(i) || !Number.isInteger(j) ||
      i < 0 || j < 0 || i >= SIDE || j >= SIDE) throw new Error("invalid tile vertex")
  const [face, level, tx, ty] = key
  const extent = 2 ** level * INTERVALS
  const u = (2*(tx*INTERVALS+i)-extent)/extent
  const v = (2*(ty*INTERVALS+j)-extent)/extent
  return unit(direction(face, u, v))
}

export function terrainFrame(latitude, longitude, heightM = 0) {
  if (!Number.isFinite(latitude) || Math.abs(latitude) > 90 ||
      !Number.isFinite(longitude) || Math.abs(longitude) > 180 ||
      !Number.isFinite(heightM) || Math.abs(heightM) > 100000)
    throw new Error("invalid terrain frame")
  const lat = latitude*Math.PI/180, lon = longitude*Math.PI/180
  const up = Math.abs(latitude) === 90 ? [0, 0, Math.sign(latitude)] :
    [Math.cos(lat)*Math.cos(lon), Math.cos(lat)*Math.sin(lon), Math.sin(lat)]
  const east = Math.abs(latitude) === 90 ? [0, 1, 0] : [-Math.sin(lon), Math.cos(lon), 0]
  const south = scale(cross(up, east), -1)
  return {origin: scale(up, EARTH_RADIUS_M + heightM), east, up, south}
}

function frameVector(frame, v) {
  return [dot(v, frame.east), dot(v, frame.up), dot(v, frame.south)]
}

export function decodeTerrainTile(record) {
  if (!validTileKey(record?.key) || typeof record.samples !== "string" ||
      record.samples.length !== TILE_BYTES/3*4)
    throw new Error("invalid terrain tile payload")
  const raw = atob(record.samples)
  if (raw.length !== TILE_BYTES) throw new Error("invalid terrain tile length")
  const bytes = Uint8Array.from(raw, c => c.charCodeAt(0))
  const view = new DataView(bytes.buffer)
  const heights = new Float64Array(SIDE*SIDE)
  for (let k=0; k<heights.length; k++) {
    const value = view.getInt32(k*4, true)
    if (value === NODATA || Math.abs(value) > 1000000)
      throw new Error("terrain sample unavailable")
    heights[k] = value/10
  }
  return {key: [...record.key], heights}
}

// Same triangle interpolation as Core; u/v are normalized tile fractions.
export function tileHeight(tile, u, v) {
  if (!Number.isFinite(u) || !Number.isFinite(v) || u < 0 || u > 1 || v < 0 || v > 1)
    throw new Error("invalid tile fractions")
  const x=u*INTERVALS, y=v*INTERVALS
  const i=Math.min(INTERVALS-1,Math.floor(x)), j=Math.min(INTERVALS-1,Math.floor(y))
  const s=x-i, t=y-j, k=j*SIDE+i
  const a=tile.heights[k], b=tile.heights[k+1], c=tile.heights[k+SIDE], d=tile.heights[k+SIDE+1]
  return s+t<=1 ? a+s*(b-a)+t*(c-a) : d+(1-s)*(c-d)+(1-t)*(b-d)
}

// Float64 body-fixed calculations; convert only local offsets to float32.
// All nearby tiles must use the same frame. Radial normals are a deliberate
// coarse visual approximation; slope lighting and mixed LOD stitching are future work.
export function sphericalTileData(tile, frame) {
  if (!validTileKey(tile?.key) || !(tile.heights instanceof Float64Array) ||
      tile.heights.length !== SIDE*SIDE) throw new Error("invalid decoded tile")
  const positions = new Float32Array(SIDE*SIDE*3)
  const normals = new Float32Array(positions.length)
  const indices = new Uint16Array(INTERVALS*INTERVALS*6)
  for (let j=0; j<SIDE; j++) for (let i=0; i<SIDE; i++) {
    const k=j*SIDE+i, h=tile.heights[k]
    if (!Number.isFinite(h) || Math.abs(h)>100000) throw new Error("terrain sample unavailable")
    const d=tileVertexDirection(tile.key,i,j)
    const p=scale(d,EARTH_RADIUS_M+h)
    positions.set(frameVector(frame,subtract(p,frame.origin)),k*3)
    normals.set(frameVector(frame,d),k*3)
  }
  let k=0
  for (let j=0; j<INTERVALS; j++) for (let i=0; i<INTERVALS; i++) {
    const a=j*SIDE+i,b=a+1,c=a+SIDE,d=c+1
    // The cube-face parameterizations have outward u cross v winding.
    indices.set([a,b,c,b,d,c],k)
    k+=6
  }
  return {positions,normals,indices}
}

export function sphericalTileGeometry(THREE, tile, frame) {
  const data=sphericalTileData(tile,frame)
  const geometry=new THREE.BufferGeometry()
  geometry.setAttribute("position",new THREE.BufferAttribute(data.positions,3))
  geometry.setAttribute("normal",new THREE.BufferAttribute(data.normals,3))
  geometry.setIndex(new THREE.BufferAttribute(data.indices,1))
  geometry.computeBoundingSphere()
  return geometry
}

// Conservative spherical cap query equivalent to Core tiles_within.
// No allocation of the global grid; caller must reduce detail/radius on budget failure.
export function nearbyTerrainKeys(latitude,longitude,radiusM,level,budget=64) {
  const {up}=terrainFrame(latitude,longitude)
  if (!Number.isFinite(radiusM) || radiusM<0 || radiusM>20000000 ||
      !Number.isInteger(level) || level<0 || level>5 ||
      !Number.isInteger(budget) || budget<1 || budget>512)
    throw new Error("invalid tile query")
  const result=[]
  const cap=radiusM/EARTH_RADIUS_M
  function visit(face,l,i,j) {
    const size=2**l
    const centre=unit(direction(face,-1+(2*i+1)/size,-1+(2*j+1)/size))
    const threshold=Math.cos(Math.min(Math.PI,cap+Math.SQRT2/size+1e-12))
    if (dot(up,centre)<threshold) return
    if(l===level) {
      if(result.length>=budget) throw new Error("tile budget exceeded")
      result.push([face,l,i,j])
      return
    }
    for(let dj=0;dj<2;dj++)for(let di=0;di<2;di++)visit(face,l+1,i*2+di,j*2+dj)
  }
  for(const face of FACES)visit(face,0,0,0)
  return result
}

// Revision-scoped LRU of decoded elevation tiles. GPU mesh ownership and
// disposal belong to the renderer, not this data cache.
export class TerrainTileCache {
  #tiles = new Map()
  #revision = null
  #capacity
  constructor(capacity=64) {
    if(!Number.isInteger(capacity)||capacity<1||capacity>512)
      throw new Error("invalid cache capacity")
    this.#capacity=capacity
  }
  get size(){return this.#tiles.size}
  get revision(){return this.#revision}
  setRevision(revision) {
    if(typeof revision!=="string"||revision.length===0||revision.length>256)
      throw new Error("invalid terrain revision")
    if(revision!==this.#revision){this.#tiles.clear();this.#revision=revision}
  }
  get(key) {
    if(!validTileKey(key))return undefined
    const id=key.join(":")
    const tile=this.#tiles.get(id)
    if(tile){this.#tiles.delete(id);this.#tiles.set(id,tile)}
    return tile
  }
  accept(reply) {
    if(this.#revision===null||reply?.revision!==this.#revision||
       !Array.isArray(reply.tiles)||reply.tiles.length<1||reply.tiles.length>8)
      throw new Error("invalid or stale terrain response")
    // Validate the entire batch before mutating the cache.
    const decoded=reply.tiles.map(decodeTerrainTile)
    const ids=decoded.map(t=>t.key.join(":"))
    if(new Set(ids).size!==ids.length)throw new Error("duplicate terrain tiles")
    for(let i=0;i<decoded.length;i++){
      this.#tiles.delete(ids[i]);this.#tiles.set(ids[i],decoded[i])
      while(this.#tiles.size>this.#capacity)this.#tiles.delete(this.#tiles.keys().next().value)
    }
  }
}
