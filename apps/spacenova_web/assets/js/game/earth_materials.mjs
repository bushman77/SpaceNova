// Appearance only. The material is shared by every recycled terrain tile.
// World-coordinate UVs preserve phase across tile boundaries and cameras.
import {EARTH_MATERIAL_DATA} from "./earth_material_data.mjs"

export const EARTH_TEXTURE_CREDIT = "Terrain materials: Poly Haven (CC0)"
const profiles = {
  desktop: {near:280,far:950,normalStrength:.42,grassScale:14,rockScale:7},
  mobile: {near:100,far:360,normalStrength:0,grassScale:14,rockScale:7},
}
export function earthMaterialProfile(lowPower=false){
  return {...profiles[lowPower?"mobile":"desktop"]}
}
export function terrainRockWeight(grade){
  const t=Math.max(0,Math.min(1,(grade-.32)/(.9-.32)))
  return t*t*(3-2*t)
}
const vertex = `
varying vec3 srTerrainPosition;
varying vec3 srTerrainNormal;
`
const fragment = `
varying vec3 srTerrainPosition;
varying vec3 srTerrainNormal;
uniform sampler2D srGrassAlbedo;
uniform sampler2D srRockAlbedo;
#ifndef SR_TERRAIN_MOBILE
uniform sampler2D srGrassNormal;
uniform sampler2D srRockNormal;
uniform sampler2D srGrassRoughness;
uniform sampler2D srRockRoughness;
#endif
uniform vec4 srTerrainParams;
uniform float srNormalStrength;
vec3 srWeights(vec3 n) {
  vec3 w=pow(abs(n),vec3(4.0));
  return w/max(dot(w,vec3(1.0)),0.0001);
}
vec3 srSample(sampler2D tex,vec3 p,vec3 w,float scale) {
  #ifdef SR_TERRAIN_MOBILE
    return texture2D(tex,p.xz/scale).rgb;
  #else
    return texture2D(tex,p.zy/scale).rgb*w.x+
      texture2D(tex,p.xz/scale).rgb*w.y+
      texture2D(tex,p.xy/scale).rgb*w.z;
  #endif
}
#ifndef SR_TERRAIN_MOBILE
vec3 srGradient(sampler2D tex,vec3 p,vec3 w,float scale) {
  vec3 a=texture2D(tex,p.zy/scale).xyz*2.0-1.0;
  vec3 b=texture2D(tex,p.xz/scale).xyz*2.0-1.0;
  vec3 c=texture2D(tex,p.xy/scale).xyz*2.0-1.0;
  // Tangential perturbations mapped along each world projection; preserve
  // the actual interpolated geometry normal for flat normal maps.
  return vec3(0.0,a.y,a.x)*w.x+vec3(b.x,0.0,b.y)*w.y+
    vec3(c.x,c.y,0.0)*w.z;
}
#endif
`

export function patchEarthMaterialShader(shader,textures,T,lowPower=false){
  const p=earthMaterialProfile(lowPower)
  const required=["#include <common>","#include <color_fragment>","#include <roughnessmap_fragment>","#include <normal_fragment_maps>"]
  if(!shader.vertexShader.includes("#include <common>")||
     !shader.vertexShader.includes("#include <begin_vertex>")||
     !required.every(s=>shader.fragmentShader.includes(s)))return false
  shader.uniforms.srGrassAlbedo={value:textures.grass.albedo}
  shader.uniforms.srRockAlbedo={value:textures.rock.albedo}
  if(!lowPower){
    shader.uniforms.srGrassNormal={value:textures.grass.normal}
    shader.uniforms.srRockNormal={value:textures.rock.normal}
    shader.uniforms.srGrassRoughness={value:textures.grass.roughness}
    shader.uniforms.srRockRoughness={value:textures.rock.roughness}
  }
  shader.uniforms.srTerrainParams={value:new T.Vector4(p.near,p.far,p.grassScale,p.rockScale)}
  shader.uniforms.srNormalStrength={value:p.normalStrength}
  shader.vertexShader=shader.vertexShader.replace("#include <common>","#include <common>\n"+vertex)
    .replace("#include <begin_vertex>",`#include <begin_vertex>
      srTerrainPosition=(modelMatrix*vec4(transformed,1.0)).xyz;
      srTerrainNormal=normalize(mat3(modelMatrix)*normal);
    `)
  shader.fragmentShader=shader.fragmentShader.replace("#include <common>",
    "#include <common>\n"+(lowPower?"#define SR_TERRAIN_MOBILE\n":"")+fragment)
    .replace("#include <color_fragment>",`#include <color_fragment>
      vec3 srN=normalize(srTerrainNormal);
      vec3 srW=srWeights(srN);
      float srGrade=length(srN.xz)/max(abs(srN.y),0.001);
      float srRock=smoothstep(0.32,0.9,srGrade);
      float srDetail=1.0-smoothstep(srTerrainParams.x,srTerrainParams.y,
        distance(cameraPosition,srTerrainPosition));
      if(srDetail>0.001){
        vec3 srGrass=srSample(srGrassAlbedo,srTerrainPosition,srW,srTerrainParams.z);
        vec3 srStone=srSample(srRockAlbedo,srTerrainPosition,srW,srTerrainParams.w);
        vec3 srColor=mix(srGrass,srStone,srRock);
        float srMacro=0.92+0.08*sin(srTerrainPosition.x/19.0)*cos(srTerrainPosition.z/23.0);
        diffuseColor.rgb=mix(diffuseColor.rgb,srColor*srMacro,srDetail);
      }
    `)
    .replace("#include <roughnessmap_fragment>",`#include <roughnessmap_fragment>
      #ifndef SR_TERRAIN_MOBILE
      if(srDetail>0.001){
        float srR=mix(srSample(srGrassRoughness,srTerrainPosition,srW,srTerrainParams.z).r,
          srSample(srRockRoughness,srTerrainPosition,srW,srTerrainParams.w).r,srRock);
        roughnessFactor=mix(roughnessFactor,clamp(srR,0.3,1.0),srDetail);
      }
      #endif
    `)
    .replace("#include <normal_fragment_maps>",`#include <normal_fragment_maps>
      #ifndef SR_TERRAIN_MOBILE
      if(srDetail>0.001){
        vec3 srG=mix(srGradient(srGrassNormal,srTerrainPosition,srW,srTerrainParams.z),
          srGradient(srRockNormal,srTerrainPosition,srW,srTerrainParams.w),srRock);
        srG-=srN*dot(srN,srG);
        normal=normalize(mat3(viewMatrix)*normalize(srN+srG*srNormalStrength*srDetail));
      }
      #endif
    `)
  return true
}

function mapUri(value){
  return typeof value==="string"&&/^data:image\/(jpeg|png);base64,[A-Za-z0-9+/=]+$/.test(value)&&value.length<=4*1024*1024
}
export function materialTexturePlan(data,lowPower=false){
  if(data?.resolution!=="1k")return []
  const roles=lowPower?["albedo"]:["albedo","normal","roughness"]
  const plan=[]
  for(const name of ["grass","rock"])for(const role of roles){
    const uri=data?.materials?.[name]?.[role]?.uri
    if(!mapUri(uri))return []
    plan.push({name,role,uri})
  }
  return plan
}

// Build-time embedded bytes only. A failed or absent pack preserves the
// existing vertex-color material. Pending loads are disposed on scene exit.
export function installEarthMaterials(T,material,{lowPower=false,data=EARTH_MATERIAL_DATA}={}){
  const plan=materialTexturePlan(data,lowPower)
  if(!plan.length||typeof T.TextureLoader!=="function"||typeof document==="undefined")
    return {dispose(){},ready:Promise.resolve(false)}
  const loader=new T.TextureLoader()
  const textures={grass:{},rock:{}}
  let disposed=false
  const loaded=new Set()
  const dispose=()=>{
    disposed=true
    for(const texture of loaded)texture.dispose()
    loaded.clear()
  }
  const ready=Promise.allSettled(plan.map(({name,role,uri})=>new Promise((resolve,reject)=>{
    loader.load(uri,texture=>{
      if(disposed){texture.dispose();resolve(false);return}
      loaded.add(texture)
      texture.wrapS=texture.wrapT=T.RepeatWrapping
      texture.colorSpace=role==="albedo"?T.SRGBColorSpace:T.NoColorSpace
      texture.anisotropy=lowPower?2:4
      texture.needsUpdate=true
      textures[name][role]=texture
      resolve(true)
    },undefined,reject)
  }))).then(results=>{
    if(disposed)return false
    if(results.some(r=>r.status!=="fulfilled"||r.value!==true)){dispose();return false}
    material.onBeforeCompile=shader=>patchEarthMaterialShader(shader,textures,T,lowPower)
    material.customProgramCacheKey=()=>"spacenova-earth-pbr-v1-"+(lowPower?"mobile":"desktop")
    material.needsUpdate=true
    return true
  })
  return {dispose,ready}
}
