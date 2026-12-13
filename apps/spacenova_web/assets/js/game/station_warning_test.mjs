import test from "node:test"
import assert from "node:assert/strict"
import {ownStationWarning, stationWarningView} from "./station_warning.mjs"

test("station warning stays separate from planetary warnings", () => {
  const data = {
    planetary_warnings: [{entity_id: 5, level: "critical", planet_id: "earth"}],
    station_warnings: [{entity_id: 5, level: "caution",
      station_id: "sol:base:earth", clearance_km: 1600}],
  }
  const own = ownStationWarning(data, 5)
  assert.equal(own.station_id, "sol:base:earth")
  assert.equal(ownStationWarning(data, 9), null)
  assert.equal(ownStationWarning({planetary_warnings: data.planetary_warnings}, 5), null)
})

test("only authoritative station warnings render; no planetary impact text", () => {
  const view = stationWarningView({
    station_id: "sol:base:mars", level: "critical", clearance_km: 42.5,
  })
  assert.match(view.label, /REFINERY/)
  assert.match(view.detail, /43 KM TO STATION HULL/)
  assert.match(view.detail, /NO DOCKING CLEARANCE/)
  assert.doesNotMatch(view.detail, /PLANETARY|TO IMPACT/)
  for (const bad of [null, {}, {level: "caution", clearance_km: -2,
      station_id: "sol:base:earth"}, {level: "caution", clearance_km: 15,
      station_id: "non-station"}, {level: "clear", clearance_km: 0,
      station_id: "sol:base:earth"}]) {
    assert.equal(stationWarningView(bad), null)
  }
})

test("Green Starbase warning reflects the open approach and no docking permission", () => {
  const base = {entity_id: 19, station_id: "sol:starbase:green",
    distance_km: 480, clearance_km: 0}
  const own = ownStationWarning({station_warnings: [
    {...base, level: "approach"}]}, 19)
  assert.equal(own.level, "approach")
  const view = stationWarningView(own)
  assert.match(view.label, /OPEN BAY APPROACH/)
  assert.match(view.detail, /480 KM FROM STARBASE CENTER/)
  assert.match(view.detail, /DOCKING UNAVAILABLE/)
  assert.match(stationWarningView({...base, level: "critical"}).label, /STARBASE HULL/)
  assert.match(stationWarningView({...base, level: "caution"}).label, /PROXIMITY/)
  assert.equal(stationWarningView({...base, level: "clear"}), null)
  assert.equal(stationWarningView({...base, distance_km: Infinity, level: "approach"}), null)
})

test("a dockable forward base says berths are open without clearing this pilot", () => {
  const base = {entity_id: 7, station_id: "sol:base:mercury",
    station_kind: "forward_base", clearance_km: 310.4, docking_available: true}
  const caution = stationWarningView({...base, level: "caution"})
  assert.match(caution.label, /MERCURIAL FORWARD BASE APPROACH/)
  assert.match(caution.detail, /310 KM TO STATION HULL/)
  assert.match(caution.detail, /BERTHS OPEN · STOP AT THE HULL TO DOCK/)
  assert.doesNotMatch(caution.detail, /NO DOCKING CLEARANCE/)
  assert.match(caution.announcement, /Come to a stop at the hull to dock/)

  // The hull stays a protected solid at a dockable station too.
  const critical = stationWarningView({...base, level: "critical"})
  assert.match(critical.label, /CRITICAL · MERCURIAL FORWARD BASE COLLISION RISK/)
  assert.match(critical.announcement, /Brake or change course/)
})

test("an undockable refinery keeps its no-clearance wording", () => {
  for (const warning of [
    {station_id: "sol:base:mars", level: "caution", clearance_km: 90},
    {station_id: "sol:base:mars", level: "caution", clearance_km: 90,
      docking_available: false},
    // A truthy-but-not-true flag is not a dockable station.
    {station_id: "sol:base:mars", level: "caution", clearance_km: 90,
      docking_available: "yes"},
  ]) {
    const view = stationWarningView(warning)
    assert.match(view.detail, /NO DOCKING CLEARANCE/)
    assert.match(view.label, /REFINERY APPROACH/)
  }
})
