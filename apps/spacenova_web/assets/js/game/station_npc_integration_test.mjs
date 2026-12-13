import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"

const read = name => readFileSync(new URL(name, import.meta.url), "utf8")
const game = read("./client.js")
const stereo = read("./stereo_view.js")
const helmet = read("./helmet_client.mjs")
const markup = read("../../../lib/spacenova_web/controllers/game_html/show.html.heex")

test("desktop NPC conversation is keyboard accessible and server authorized", () => {
  assert.match(game, /handleStationNpcKey\(event\)/)
  assert.match(game, /event\.code !== "KeyE"/)
  assert.match(game, /this\.channel\.push\(repair \? "station_repair" : "station_talk"/)
  assert.match(game, /repair \? \{\} : \{attendant_id: id, topic\}/)
  assert.match(game, /this\.stationWalking\?\.release\(\)/)
  assert.match(game, /nearestStationAttendant\(this\.stationPosition, this\.stationAttendants\)/)
  assert.match(game, /this\.root\.querySelector\("#station-npc-dialogue"\)/)
  assert.match(game, /button\.textContent = option\.label/)
  assert.match(markup, /id="station-npc-dialogue"/)
  assert.match(markup, /aria-modal="true"/)
  assert.match(markup, /id="station-npc-prompt"/)
  assert.match(game, /this\.openStationOutfitting\(\)/)
  assert.match(markup, /id="station-outfitting-panel"/)
})

test("the paired SBS viewer renders the same server-owned kiosk staff without commands", () => {
  assert.match(stereo, /const attendants = \(client\.stationAttendants \|\| \[\]\)\.filter\(npc =>\s*npc && \(!npc\.station_id \|\| npc\.station_id === stationId\)\)/)
  assert.match(stereo, /this\.hangar\.update\(client\.stationPosition, time, attendants,\s*client\.stationPilots \|\| \[\], client\.selfId\)/)
  assert.match(helmet, /this\.stationAttendants = Array\.isArray\(map\.station_attendants\)/)
  assert.doesNotMatch(helmet, /channel\.push\("station_talk"/)
})

test("station console lists each attendant's live service", () => {
  assert.match(markup, /Station attendants are present at each kiosk/)
  assert.match(markup, /Mara Venn offers complimentary hull and shield repairs/)
  assert.match(markup, /Ilya Quill sells equipment for credits/)
  assert.match(markup, /Tarek Sol buys your cargo and sells common goods/)
  assert.doesNotMatch(markup, /cargo trading remains offline/)
})

 test("repair updates the parked hull HUD even if the conversation closes", () => {
  const repair = game.slice(game.indexOf("  askStationNpc(id, topic) {"),
    game.indexOf("  sendStationOutfitting("))
  assert.ok(repair.indexOf("this.applyShipConditionHud(response.repair)") >= 0)
  assert.ok(repair.indexOf("this.applyShipConditionHud(response.repair)") <
    repair.indexOf("if (!this.stationNpcDialogOpen || seq !== this.stationNpcRequestSeq)"))
  assert.match(game, /this\.applyShipConditionHud\(response\.ship_condition\)/)
  assert.match(game, /this\.applyShipConditionHud\(response\.combat\)/)
  assert.match(game, /updateCombatHud\(\) \{[\s\S]*?if \(ownShip && !this\.docked\)/)
})
