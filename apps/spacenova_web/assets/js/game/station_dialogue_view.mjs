// Presentation only: copy visible labels, never action IDs or raw replies.
// The desktop remains the sole source of NPC interaction commands.
const text = (value, max) => typeof value === "string" ? Array.from(value.trim()).slice(0, max).join("") : ""
export function projectStationDialogue(value) {
  if (!value || typeof value !== "object" || value.open !== true) return null
  const options = Array.isArray(value.options) ? value.options.slice(0, 64).map(x => text(x, 240)) : []
  const selected = Number.isInteger(value.selected) && value.selected >= 0 &&
    value.selected < options.length ? value.selected : -1
  return {open:true, name:text(value.name,96), role:text(value.role,96),
    message:text(value.message,4000), options, selected, busy:value.busy === true}
}

export function stationDialogueFromDom(root, {open, busy} = {}) {
  if (!open || root.querySelector("#station-npc-dialogue")?.style.display !== "flex") return null
  const buttons = Array.from(root.querySelectorAll("#station-npc-options [data-station-topic]"))
    .filter(button => !button.disabled && !button.hidden)
  const label = id => root.querySelector(id)?.textContent || ""
  return projectStationDialogue({open:true, busy, name:label("#station-npc-name"),
    role:label("#station-npc-role"), message:label("#station-npc-message"),
    options:buttons.map(button => button.textContent),
    selected:buttons.findIndex(button => button.hasAttribute("data-gamepad-selected"))})
}

export function dialoguePage(view, count = 5) {
  const first = view.selected < 0 ? 0 : Math.floor(view.selected / count) * count
  return {first, total:view.options.length, options:view.options.slice(first, first + count)}
}

// Word wrapping uses measured glyph widths rather than cutting off long text.
export function dialogueLines(value, fits, limit) {
  const lines = []
  let line = ""
  for (const word of value.split(/\s+/).filter(Boolean)) {
    if (line && !fits(line + " " + word)) { lines.push(line); line = "" }
    if (!fits(word)) {
      for (const ch of word) {
        if (line && !fits(line + ch)) { lines.push(line); line = "" }
        line += ch
      }
    } else line += (line ? " " : "") + word
  }
  if (line) lines.push(line)
  if (lines.length <= limit) return lines
  const out = lines.slice(0, limit)
  let tail = out[limit - 1]
  while (tail && !fits(tail + "…")) tail = tail.slice(0, -1)
  out[limit - 1] = tail + "…"
  return out
}

export function paintStationDialogue(ctx, view) {
  const width = 1024, height = 960
  ctx.fillStyle = "#08151f"; ctx.fillRect(0,0,width,height)
  ctx.strokeStyle = "#53e6ae"; ctx.lineWidth = 5; ctx.strokeRect(8,8,width-16,height-16)
  const draw = (value, x, y, size, color, bold = false) => {
    ctx.font = (bold ? "bold " : "") + size + "px sans-serif"
    ctx.fillStyle = color; ctx.fillText(value,x,y, width-x-35)
  }
  draw(view.role || "STATION ATTENDANT",44,63,29,"#6ee7b7",true)
  draw(view.name || "Contact",44,113,44,"#f0fdfa",true)
  ctx.font = "33px sans-serif"
  const message = dialogueLines(view.message, s => ctx.measureText(s).width <= 936, 8)
  message.forEach((line,i)=>draw(line,44,165+i*38,33,"#e0edf2"))
  const page = dialoguePage(view)
  const startY = 480, rowHeight = 76
  page.options.forEach((label,i)=>{
    const selected = page.first+i === view.selected
    const y = startY+i*rowHeight
    ctx.fillStyle = selected ? "#17594d" : "#112c40"
    ctx.fillRect(35,y,954,68)
    ctx.strokeStyle = selected ? "#83ffd0" : "#325a6c"
    ctx.lineWidth = selected ? 5 : 2
    ctx.strokeRect(35,y,954,68)
    ctx.font = "30px sans-serif"
    const lines = dialogueLines(label,s=>ctx.measureText(s).width <= 890,2)
    lines.forEach((line,j)=>draw(line,56,y+(lines.length === 1 ? 44 : 29)+j*31,30,"#ecfdf5",selected))
  })
  draw(view.busy ? "Waiting for response…" : "D-pad / stick: Select   A: Confirm   B: Close",44,900,30,"#6ee7b7",true)
  if (page.total > 5) draw((page.first+1)+"–"+(page.first+page.options.length)+" of "+page.total,44,938,24,"#b8d6d7")
}
