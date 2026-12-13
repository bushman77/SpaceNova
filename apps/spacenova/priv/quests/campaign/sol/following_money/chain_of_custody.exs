%{
  id: "sol.following_money.chain_of_custody",
  chapter: "sol.following_money",
  revision: 1,
  title: "Chain of Custody",
  presentation: %{
    chapter_title: "Following the Money",
    speaker: "Orin Dask",
    station: "Mercurial Forward Base Operations",
    available: %{
      text: "A word before you undock. The signed extract needs to reach Rook in person.",
      objective: "Speak to Orin Dask at Mercury and accept Chain of Custody"
    },
    active: %{
      text: "Keep the signed extract offline. If intercepted, defeat the attacker or accept its surrender. If you withdraw or lose, return to Mercury and begin a new voyage.",
      objective: "Fly directly from Mercury to the charted Green Starbase and resolve the interception"
    },
    ready: %{
      text: "The return-leg interception is resolved. Deliver the signed extract to Juno Rook.",
      objective: "Dock at Green Starbase and deliver the Mercury ledger to Juno Rook"
    },
    completed: %{
      text: "Ledger secured. Payment confirmed. Come back when you're ready to look at the Jovian contractor.",
      objective: "Following the Money complete. Await the next assignment from Juno Rook."
    }
  },
  prerequisite: %{
    mission_id: "sol.following_money.mercury_ledger",
    chapter: "sol.following_money",
    flags: ["account_confirmed", "refinery_access_log"],
    receipts: ["sol.following_money.mercury_ledger"]
  },
  offer: %{
    station: "sol:base:mercury",
    npc: "operations",
    topic: "following_money.offer_secure_witness"
  },
  accept: %{
    station: "sol:base:mercury",
    npc: "operations",
    topic: "following_money.accept_secure_witness"
  },
  objectives: [
    %{
      id: "resolve_transit",
      evidence: "transit_secured",
      requires: [],
      event: "combat_resolved",
      combat: %{script: "following_money_intercept"},
      label: "Resolve the Cinder-04 interception"
    },
    %{
      id: "deliver_ledger",
      evidence: "ledger_delivered",
      requires: ["resolve_transit"],
      event: "settlement",
      contact: %{
        station: "sol:starbase:green",
        npc: "missions",
        topic: "following_money.deliver_ledger"
      }
    }
  ],
  turn_in: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.deliver_ledger"
  },
  reward_credits: 700
}
