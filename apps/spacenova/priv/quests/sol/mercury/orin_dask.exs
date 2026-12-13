# Ordinary dialogue comes from Core's roster; mission topics are scripted.
%{
  npc: "operations",
  station: "sol:base:mercury",
  name: "Orin Dask",
  revision: 1,
  topics: [
    %{
      id: "refinery",
      label: "What does the refinery produce?",
      response: "Rare ores and refined minerals, and rather more of the second than the first. Everything else we need arrives on somebody else's ship. That is the standing trouble with an industrial posting."
    },
    %{
      id: "following_money.refinery_access_log",
      label: "Request the operational access log",
      response: """
      You have an authorization reference. You want to know whether it was actually used against our loading schedules. That's different from asking what we sell.

      I'll pull it, and I'll tell you why. We run to tight standards here because the alternative kills people, and a standard you can buy your way around isn't one.

      The authorization was exercised against our schedules for months. The clearing house can tell you what somebody paid for; it can't tell you what happened on my loading floor. Look at this associated handling instruction: a Jovian contractor, with a registered handling point, on a consignment we never dispatched. There's no matching entry in our manifests.

      Signed offline extract transferred locally to your ship. Five hundred credits, on the Helios account, not mine.
      """
    },
    %{
      id: "following_money.offer_secure_witness",
      label: "A word before you undock",
      response: """
      I pulled that log against my own operation and my name is on the query. I'm not asking for protection; I'm asking you to get it to your liaison. The ordinary exchange relay is part of the system we're checking. I've given you a signed offline extract with its local provenance, not a message for that relay. Rook can verify it against the records you already have, in person.

      I'll file it as a routine standards review. That keeps me boring. What it does not do is help you, because if anyone is watching that account, the interesting ship in this system for the next few hours is yours.

      Seven hundred credits, authorized by Rook. Get it to Green Starbase and account for any interception on that return leg before Rook closes the case.
      """
    },
    %{
      id: "following_money.accept_secure_witness",
      label: "Accept — 700 credits",
      response: "Take the charted route from Mercury directly to Green Starbase. Keep the signed extract offline and resolve any interception before you deliver it to Rook."
    }
  ]
}
