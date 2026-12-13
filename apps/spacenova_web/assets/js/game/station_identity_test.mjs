import test from "node:test"
import assert from "node:assert/strict"
import {
  stationName, stationBanner, stationLaunchLabel, ownStationId, pilotsAtStation,
  stationArrivalGuidance,
} from "./station_identity.mjs"

test("canonical identifiers map to pilot-facing station names", () => {
  assert.equal(stationName("sol:starbase:green"), "Green Starbase")
  assert.equal(stationName("sol:base:mercury"), "Mercurial Forward Base")
  assert.equal(stationName("sol:base:earth"), "Earth Forward Base")
  // An undockable refinery has no station name of its own yet.
  assert.equal(stationName("sol:base:mars"), null)
  assert.equal(stationName("sol:refinery:mercury"), null)
  assert.equal(stationName(null), null)
  assert.equal(stationName(undefined), null)
  assert.equal(stationName(42), null)
})

test("banners name known stations and fall back to the refinery wording", () => {
  assert.equal(stationBanner("sol:starbase:green"), "GREEN STARBASE")
  assert.equal(stationBanner("sol:base:mercury"), "MERCURIAL FORWARD BASE")
  assert.equal(stationBanner("sol:base:earth"), "EARTH FORWARD BASE")
  assert.equal(stationBanner("sol:base:mars"), "REFINERY")
  assert.equal(stationBanner("sol:base:pluto"), "REFINERY")
  assert.equal(stationBanner("sol:refinery:mars"), null)
  assert.equal(stationBanner(null), null)
  assert.equal(stationBanner("../etc"), null)
})

test("launch labels name the station being left", () => {
  assert.equal(stationLaunchLabel("sol:starbase:green"), "Launch from Green Starbase")
  assert.equal(stationLaunchLabel("sol:base:mercury"),
    "Launch from Mercurial Forward Base")
  assert.equal(stationLaunchLabel("sol:base:earth"), "Launch from Earth Forward Base")
  assert.equal(stationLaunchLabel("sol:surface:earth:arrival_site"), "Ship berthed in orbit")
  assert.equal(stationLaunchLabel(null), "Launch from station")
})

test("the pilot's own berth comes only from their own avatar entry", () => {
  const snapshot = {station_avatars: [
    {player_id: 11, station_id: "sol:starbase:green", room_id: "main_hangar"},
    {player_id: 12, station_id: "sol:base:mercury", room_id: "concourse"},
  ]}
  assert.equal(ownStationId(snapshot, 12), "sol:base:mercury")
  assert.equal(ownStationId(snapshot, "12"), "sol:base:mercury")
  assert.equal(ownStationId(snapshot, 11), "sol:starbase:green")
  assert.equal(ownStationId(snapshot, 99), null)
  assert.equal(ownStationId(snapshot, null), null)
  assert.equal(ownStationId({}, 12), null)
  assert.equal(ownStationId({station_avatars: "nope"}, 12), null)
  assert.equal(ownStationId({station_avatars: [{player_id: 12}]}, 12), null)
})

test("a foreign station's pilots are never drawn inside this interior", () => {
  const avatars = [
    {player_id: 11, station_id: "sol:starbase:green"},
    {player_id: 12, station_id: "sol:base:mercury"},
    {player_id: 13, station_id: "sol:base:mercury"},
  ]
  assert.deepEqual(pilotsAtStation(avatars, "sol:base:mercury").map(a => a.player_id),
    [12, 13])
  assert.deepEqual(pilotsAtStation(avatars, "sol:starbase:green").map(a => a.player_id),
    [11])
  assert.deepEqual(pilotsAtStation(avatars, null), [])
  assert.deepEqual(pilotsAtStation(null, "sol:base:mercury"), [])
  // The server-scoped roster omits the station; those entries are already
  // known to belong to this pilot's own station.
  assert.deepEqual(
    pilotsAtStation([{player_id: 14}], "sol:base:mercury").map(a => a.player_id), [14])
})

test("arrival guidance does not send a pilot to an unstaffed concourse", () => {
  assert.match(stationArrivalGuidance("sol:starbase:green"),
    /small illuminated door at the back of the hangar/)
  // A forward base reuses that geometry but its service rooms are empty.
  const forward = stationArrivalGuidance("sol:base:mercury")
  assert.doesNotMatch(forward, /illuminated door/)
  assert.match(forward, /spoken to with E/)
  assert.match(stationArrivalGuidance("sol:base:earth"), /Earth Transit Desk/)
  assert.match(stationArrivalGuidance("sol:base:earth"), /Board shuttle to Earth/)
  // Nothing is promised about a station the client cannot name.
  assert.equal(stationArrivalGuidance("sol:base:mars"), "Your ship is secure.")
  assert.equal(stationArrivalGuidance(null), "Your ship is secure.")
})
