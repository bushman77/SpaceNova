import test from "node:test"
import assert from "node:assert/strict"
import {technologyLayout,renderTechnology,renderSkills} from "./pilot_progression.mjs"

const nodes=[
  {id:"drive",name:"Drive",discipline:"engineering",state:"opportunity",dependencies:["materials","energy","unknown"],
    prerequisites:{kind:"group",mode:"any",children:[{kind:"undiscovered",label:"Undiscovered prerequisite"},{kind:"technology",label:"Energy",satisfied:false}]},
    blockers:[{kind:"facility",label:"Research bench"}]},
  {id:"materials",name:"Materials",discipline:"engineering",state:"opportunity",dependencies:["foundation"]},
  {id:"energy",name:"Energy",discipline:"engineering",state:"opportunity",dependencies:["foundation"]},
  {id:"foundation",name:"Foundation",discipline:"engineering",state:"researched",dependencies:[]}
]
test("technology layout preserves dependency depth and never draws missing nodes",()=>{
  const {layers,edges}=technologyLayout(nodes)
  assert.deepEqual(layers.map(layer=>layer.map(n=>n.id)),[["foundation"],["materials","energy"],["drive"]])
  assert.equal(edges.length,4)
  assert.ok(edges.every(e=>e.from!=="unknown"))
})

function dom(){
  const doc={defaultView:null,createElement(tag){
    return {tag,ownerDocument:doc,dataset:{},attributes:{},children:[],listeners:{},
      append(...children){this.children.push(...children)},
      replaceChildren(...children){this.children=children},
      setAttribute(k,v){this.attributes[k]=v},
      addEventListener(k,v){this.listeners[k]=v}}
  }}
  return doc.createElement("div")
}
const walk=node=>[node,...node.children.flatMap(walk)]
const content=node=>walk(node).map(n=>n.textContent||"").join(" ")

test("research inspector preserves visible prerequisites and shows missing work",()=>{
  const root=dom(),selected=[]
  const stop=renderTechnology(root,{available:true,technologies:nodes},"foundation",id=>selected.push(id))
  const buttons=walk(root).filter(el=>el.tag==="button")
  assert.equal(buttons.length,4)
  assert.equal(selected.at(-1),"foundation")
  buttons.find(b=>b.attributes["aria-label"].startsWith("Drive")).listeners.click()
  assert.equal(selected.at(-1),"drive")
  assert.match(content(root),/Any one of these/)
  assert.match(content(root),/Undiscovered prerequisite/)
  assert.match(content(root),/Facility: Research bench/)
  stop()
})
test("practice and competency are distinct, including untrained pilots",()=>{
  const root=dom()
  renderSkills(root,{available:true,technologies:nodes,skills:[
    {id:"mining",name:"Mining",competency:0,practice_events:9,summary:"Extraction"},
    {id:"engineering",name:"Engineering",competency:2,practice_events:4,summary:"Assembly"}
  ]})
  assert.match(content(root),/Mining Untrained Verified practice: 9/)
  assert.match(content(root),/Engineering Competency 2 Verified practice: 4/)
  assert.match(content(root),/Competency advancement and bonuses are not yet enabled/)
  assert.match(content(root),/Research: Drive/)
})

test("starter experimentation controls submit the exact stage and obey server readiness",()=>{
  const root=dom(),calls=[]
  const node={...nodes[0],starter_work:{stage:"prototype",label:"Assemble stone joint",
    inputs:[{name:"Granite",held:2,quantity:2}],ready:true}}
  const render=(ready,busy=false)=>renderTechnology(root,{available:true,technologies:[{...node,
    starter_work:{...node.starter_work,ready,reason:"requirements_unmet"}}]},node.id,null,(...args)=>calls.push(args),busy)
  render(true)
  let action=walk(root).find(el=>el.textContent==="Assemble stone joint")
  assert.equal(action.disabled,false)
  action.listeners.click()
  assert.deepEqual(calls,[["drive","prototype"]])
  assert.match(content(root),/Granite 2\/2/)
  render(false)
  action=walk(root).find(el=>el.textContent==="Assemble stone joint")
  assert.equal(action.disabled,true)
  action.listeners.click()
  assert.equal(calls.length,1)
  render(true,true)
  assert.equal(walk(root).find(el=>el.textContent==="Assemble stone joint").disabled,true)
})
