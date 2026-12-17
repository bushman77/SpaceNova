// The server sends only discovered nodes. Never infer/unlock technology or
// competency in this view. Graph layers are a visual layout, not tech tiers.
const states={opportunity:"Requirements unmet",eligible:"Eligible",in_progress:"In research",
  researched:"Researched",manufacturable:"Manufacturable"}
const stateLabel=state=>states[state]??"Unavailable"
const known=node=>["researched","manufacturable"].includes(node?.state)
const human=id=>String(id??"").replaceAll("_"," ").replace(/^./,c=>c.toUpperCase())

export function technologyLayout(nodes=[]){
  const index=new Map(nodes.map(node=>[node.id,node]))
  const layers=[],depths=new Map(),visiting=new Set()
  const depth=id=>{
    if(depths.has(id))return depths.get(id)
    if(visiting.has(id))return 0 // malformed client data must not recurse forever
    visiting.add(id)
    const parents=(index.get(id)?.dependencies||[]).filter(dep=>index.has(dep)&&dep!==id)
    const value=parents.length?1+Math.max(...parents.map(depth)):0
    visiting.delete(id);depths.set(id,value);return value
  }
  for(const node of nodes){
    const level=depth(node.id)
    ;(layers[level]??=[]).push(node)
  }
  const edges=nodes.flatMap(node=>(node.dependencies||[]).filter(dep=>index.has(dep)&&dep!==node.id)
    .map(dep=>({from:dep,to:node.id})))
  return {layers:layers.filter(Boolean),edges}
}

function el(doc,tag,className="",label=null){
  const node=doc.createElement(tag)
  if(className)node.className=className
  if(label!==null)node.textContent=String(label)
  return node
}
function requirementItem(doc,expression){
  if(!expression)return null
  if(expression.kind==="group"){
    if(!expression.children?.length)return null
    const item=el(doc,"li","progression-requirement",expression.mode==="any"?"Any one of these:":"All of these:")
    const nested=el(doc,"ul","progression-req-list")
    for(const child of expression.children){
      const row=requirementItem(doc,child);if(row)nested.append(row)
    }
    item.append(nested);return item
  }
  return el(doc,"li",expression.satisfied?"progression-met":"progression-unmet",
    (expression.satisfied?"✓ ":"• ")+expression.label)
}

function renderRequirements(inspector,node,onWork,busy){
  const doc=inspector.ownerDocument
  if(!node){inspector.replaceChildren(el(doc,"p","","Select a technology."));return}
  const title=el(doc,"h3","progression-detail-title",node.name)
  const status=el(doc,"p","progression-state",stateLabel(node.state))
  status.dataset.state=node.state
  const discipline=el(doc,"p","progression-muted",human(node.discipline))
  inspector.replaceChildren(title,status,discipline)
  if(node.site)inspector.append(el(doc,"p","progression-site","Research location: "+node.site))
  if(node.retired)inspector.append(el(doc,"p","progression-muted","Retired research; existing knowledge is retained."))
  if(!known(node)){
    inspector.append(el(doc,"h4","progression-subtitle","Technology prerequisites"))
    const requirements=el(doc,"ul","progression-req-list")
    const item=requirementItem(doc,node.prerequisites)
    requirements.append(item||el(doc,"li","progression-met","No prerequisite technologies"))
    inspector.append(requirements)
    const missing=(node.blockers||[]).filter(b=>b.kind!=="research_site")
    if(missing.length){
      inspector.append(el(doc,"h4","progression-subtitle","Required research work"))
      const list=el(doc,"ul","progression-req-list")
      const labels={evidence:"Evidence",facility:"Facility",skill:"Skill",retired:"Status"}
      for(const b of missing){
        const value=(labels[b.kind]||"Requirement")+": "+b.label+
          (b.kind==="skill"?" ("+b.held+"/"+b.required+")":"")
        list.append(el(doc,"li","progression-unmet",value))
      }
      inspector.append(list)
    }
  }
  const work=node.starter_work
  if(work){
    inspector.append(el(doc,"h4","progression-subtitle","Portable research bench"))
    if(work.inputs?.length)inspector.append(el(doc,"p","progression-muted",
      work.inputs.map(input=>input.name+" "+input.held+"/"+input.quantity).join(" · ")))
    const button=el(doc,"button","nav-button w-full text-xs",work.label)
    button.type="button";button.disabled=busy||!work.ready||!onWork
    button.addEventListener("click",()=>{if(!button.disabled)onWork(node.id,work.stage)})
    inspector.append(button)
    if(!work.ready){
      const reason={basic_research_bench_required:"Craft and carry a Basic Research Bench.",
        return_to_earth_settlement:"Return to the Earth settlement to unfold the bench.",
        requirements_unmet:"Meet prerequisites and supply the required materials."}
      inspector.append(el(doc,"p","progression-muted",reason[work.reason]||"Research step unavailable."))
    }
  }
  if(node.unlocks?.length){
    inspector.append(el(doc,"h4","progression-subtitle","Unlocks"))
    const list=el(doc,"ul","progression-req-list")
    for(const name of node.unlocks)list.append(el(doc,"li","",name))
    inspector.append(list)
  }
}

function edgesOnCanvas(graph,canvas,buttons,edges,nodes){
  const bounds=graph.getBoundingClientRect(),width=graph.clientWidth,height=graph.clientHeight
  if(!width||!height)return
  const scale=Math.min(2,graph.ownerDocument.defaultView?.devicePixelRatio||1)
  canvas.width=Math.ceil(width*scale);canvas.height=Math.ceil(height*scale)
  const ctx=canvas.getContext("2d")
  if(!ctx)return
  ctx.scale(scale,scale)
  ctx.lineWidth=1.5
  for(const {from,to} of edges){
    const a=buttons.get(from)?.getBoundingClientRect(),b=buttons.get(to)?.getBoundingClientRect()
    if(!a||!b)continue
    const x1=a.right-bounds.left,y1=(a.top+a.bottom)/2-bounds.top
    const x2=b.left-bounds.left,y2=(b.top+b.bottom)/2-bounds.top
    const mid=(x1+x2)/2
    ctx.strokeStyle=known(nodes.get(from))?"#66cba2":"#3c718c"
    ctx.beginPath();ctx.moveTo(x1,y1);ctx.bezierCurveTo(mid,y1,mid,y2,x2-5,y2);ctx.stroke()
    ctx.fillStyle=ctx.strokeStyle
    ctx.beginPath();ctx.moveTo(x2,y2);ctx.lineTo(x2-6,y2-4);ctx.lineTo(x2-6,y2+4);ctx.closePath();ctx.fill()
  }
}

export function renderTechnology(container,progression,selectedId,onSelect,onWork,busy=false){
  if(!container)return ()=>{}
  const doc=container.ownerDocument
  if(!progression?.available){
    container.replaceChildren(el(doc,"p","progression-muted","Progression data unavailable. Refresh after connecting to the updated server."))
    return ()=>{}
  }
  const nodes=progression.technologies||[]
  if(!nodes.length){
    container.replaceChildren(el(doc,"p","progression-muted","No technologies discovered."))
    return ()=>{}
  }
  const index=new Map(nodes.map(n=>[n.id,n]))
  const {layers,edges}=technologyLayout(nodes)
  const layout=el(doc,"div","progression-tech-layout")
  const scroll=el(doc,"div","progression-graph-scroll")
  const graph=el(doc,"div","progression-graph")
  const canvas=el(doc,"canvas","progression-edges")
  canvas.setAttribute("aria-hidden","true")
  graph.append(canvas)
  const inspector=el(doc,"aside","progression-inspector")
  inspector.setAttribute("aria-label","Technology requirements")
  const buttons=new Map()
  const select=id=>{
    if(!index.has(id))return
    for(const [key,button] of buttons)button.setAttribute("aria-pressed",String(key===id))
    renderRequirements(inspector,index.get(id),onWork,busy);onSelect?.(id)
  }
  for(const layer of layers){
    const column=el(doc,"div","progression-layer")
    for(const node of layer){
      const button=el(doc,"button","progression-tech-node")
      button.type="button"
      button.dataset.state=node.state
      button.setAttribute("aria-label",node.name+", "+stateLabel(node.state))
      button.append(el(doc,"strong","progression-node-title",node.name),
        el(doc,"span","progression-node-discipline",human(node.discipline)),
        el(doc,"span","progression-node-state",stateLabel(node.state)))
      button.addEventListener("click",()=>select(node.id))
      buttons.set(node.id,button);column.append(button)
    }
    graph.append(column)
  }
  scroll.append(graph);layout.append(scroll,inspector)
  container.replaceChildren(
    el(doc,"p","progression-note","Discovered technologies · Complete the introductory experiments at a portable research bench; other facilities remain unavailable."),
    layout)
  select(index.has(selectedId)?selectedId:nodes[0].id)
  const win=doc.defaultView
  const draw=()=>edgesOnCanvas(graph,canvas,buttons,edges,index)
  const frame=win?.requestAnimationFrame?.(draw)
  const observer=win?.ResizeObserver?new win.ResizeObserver(draw):null
  observer?.observe(graph)
  return ()=>{observer?.disconnect();if(frame!==undefined)win?.cancelAnimationFrame?.(frame)}
}

export function renderSkills(container,progression){
  if(!container)return
  const doc=container.ownerDocument
  if(!progression?.available){
    container.replaceChildren(el(doc,"p","progression-muted","Skill data unavailable. Refresh after connecting to the updated server."))
    return
  }
  const grid=el(doc,"div","progression-skill-grid")
  for(const skill of progression.skills||[]){
    const card=el(doc,"section","progression-skill-card")
    const title=el(doc,"h3","progression-node-title",skill.name)
    const competency=el(doc,"p","progression-state",skill.competency>0?"Competency "+skill.competency:"Untrained")
    const work=el(doc,"p","progression-practice","Verified practice: "+skill.practice_events)
    card.append(title,competency,work,el(doc,"p","progression-muted",skill.summary))
    const related=(progression.technologies||[]).filter(node=>node.discipline===skill.id)
    if(related.length)card.append(el(doc,"p","progression-related","Research: "+related.map(node=>node.name).join(" · ")))
    grid.append(card)
  }
  container.replaceChildren(el(doc,"p","progression-note",
    "Independent disciplines · Verified work is recorded separately. Competency advancement and bonuses are not yet enabled."),grid)
}
