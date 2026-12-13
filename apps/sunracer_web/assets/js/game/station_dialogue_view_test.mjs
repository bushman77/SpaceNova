import test from "node:test"
import assert from "node:assert/strict"
import {projectStationDialogue, dialoguePage, dialogueLines, stationDialogueFromDom} from "./station_dialogue_view.mjs"

test("projection retains display labels but never topic IDs or raw metadata", () => {
  const v=projectStationDialogue({open:true,name:"Transit",role:"Transport",message:"Welcome",options:["One","Two"],selected:1,busy:false,topic_id:"private",currency:999})
  assert.deepEqual(v,{open:true,name:"Transit",role:"Transport",message:"Welcome",options:["One","Two"],selected:1,busy:false})
  assert.equal(projectStationDialogue({open:false}),null)
  assert.equal(projectStationDialogue({...v,selected:2}).selected,-1)
})

test("the visible page follows the controller selection and wraps long text", () => {
  const v=projectStationDialogue({open:true,options:Array.from({length:12},(_,i)=>String(i)),selected:11})
  assert.deepEqual(dialoguePage(v),{first:10,total:12,options:["10","11"]})
  assert.deepEqual(dialogueLines("one two three",s=>s.length<=7,4),["one two","three"])
  assert.equal(dialogueLines("one two three four",s=>s.length<=7,1)[0].endsWith("…"),true)
})

test("DOM mirror follows the exact marked button and disappears on close", () => {
  const nodes={"#station-npc-dialogue":{style:{display:"flex"}},"#station-npc-name":{textContent:"Transit"}}
  const buttons=[{textContent:"A",hasAttribute:()=>false},{textContent:"B",hasAttribute:()=>true}]
  const root={querySelector:k=>nodes[k],querySelectorAll:()=>buttons}
  assert.equal(stationDialogueFromDom(root,{open:true}).selected,1)
  nodes["#station-npc-dialogue"].style.display="none"
  assert.equal(stationDialogueFromDom(root,{open:true}),null)
})
