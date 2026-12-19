import test from "node:test"
import assert from "node:assert/strict"
import {earthMaterialProfile,terrainRockWeight,materialTexturePlan,patchEarthMaterialShader,installEarthMaterials} from "./earth_materials.mjs"

import {createHash} from "node:crypto"
import {EARTH_MATERIAL_DATA} from "./earth_material_data.mjs"

test("the checkout includes the six verified Earth terrain maps", () => {
  const maps = materialTexturePlan(EARTH_MATERIAL_DATA)
  assert.equal(maps.length, 6)
  assert.equal(materialTexturePlan(EARTH_MATERIAL_DATA, true).length, 2)
  for (const {name, role, uri} of maps) {
    const bytes = Buffer.from(uri.split(",")[1], "base64")
    const digest = createHash("sha256").update(bytes).digest("hex")
    assert.equal(digest, EARTH_MATERIAL_DATA.materials[name][role].sha256, name + "/" + role)
  }
})

const uri="data:image/jpeg;base64,/9j/"
const maps={albedo:{uri},normal:{uri},roughness:{uri}}
const data={resolution:"1k",materials:{grass:maps,rock:maps}}

test("desktop uses six embedded maps and mobile only two; absent/invalid pack falls back",()=>{
  assert.equal(materialTexturePlan(data).length,6)
  assert.equal(materialTexturePlan(data,true).length,2)
  assert.deepEqual(materialTexturePlan(null),[])
  assert.deepEqual(materialTexturePlan({resolution:"1k",materials:{grass:maps}}),[])
  assert.ok(earthMaterialProfile(true).far<earthMaterialProfile().far)
  assert.equal(terrainRockWeight(.1),0)
  assert.equal(terrainRockWeight(1),1)
  assert.ok(terrainRockWeight(.6)>0&&terrainRockWeight(.6)<1)
})

test("shader injects world-coordinate slope blend, PBR maps and mobile branch",()=>{
  const T={Vector4:class{constructor(...args){this.args=args}}}
  for(const mobile of [false,true]){
    const shader={uniforms:{},vertexShader:"#include <common>\n#include <begin_vertex>",
      fragmentShader:"#include <common>\n#include <color_fragment>\n#include <roughnessmap_fragment>\n#include <normal_fragment_maps>"}
    assert.equal(patchEarthMaterialShader(shader,{grass:maps,rock:maps},T,mobile),true)
    assert.match(shader.vertexShader,/modelMatrix\*vec4\(transformed,1\.0\)/)
    assert.match(shader.fragmentShader,/smoothstep\(0\.32,0\.9,srGrade\)/)
    assert.equal(Boolean(shader.uniforms.srGrassNormal),!mobile)
    assert.equal(shader.fragmentShader.includes("#define SR_TERRAIN_MOBILE"),mobile)
  }
  const bad={uniforms:{},vertexShader:"",fragmentShader:""}
  assert.equal(patchEarthMaterialShader(bad,{},T),false)
  assert.deepEqual(bad.uniforms,{})
})

test("no-browser or empty data does not mutate fallback material",async()=>{
  const material={}
  const instance=installEarthMaterials({},material,{data:null})
  assert.equal(await instance.ready,false)
  instance.dispose()
  assert.deepEqual(material,{})
})
