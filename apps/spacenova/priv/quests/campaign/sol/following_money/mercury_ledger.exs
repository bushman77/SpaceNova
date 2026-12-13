%{
  id: "sol.following_money.mercury_ledger",
  chapter: "sol.following_money",
  revision: 1,
  title: "The Mercury Ledger",
  presentation: %{
    chapter_title: "Following the Money",
    speaker: "Juno Rook",
    station: "Green Starbase Mission Office",
    available: %{
      text: "Ask me about the Mercury ledger when you're ready to fly.",
      objective: "Speak to Juno Rook and accept the Mercury ledger assignment"
    },
    active: %{
      text: "Ask Nadia what VX-204 actually purchased.",
      objective: "Travel to Venus and contact Nadia Pell"
    },
    ready: %{
      text: "Use the authorization reference to request the operational access log.",
      objective: "Dock at the Mercurial Forward Base and speak to Operations"
    },
    completed: %{
      text: "The signed offline extract is secured and the payment is settled.",
      objective: "The Mercury Ledger complete. Await the next assignment from Orin Dask"
    }
  },
  prerequisite: %{
    mission_id: "sol.following_money.account_holder",
    chapter: "sol.following_money",
    flags: ["clearing_counterparty", "depot_consignment"],
    receipts: ["sol.following_money.account_holder"]
  },
  offer: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.offer_mercury_ledger"
  },
  accept: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.accept_mercury_ledger"
  },
  objectives: [
    %{
      id: "confirm_account",
      evidence: "account_confirmed",
      requires: [],
      event: "dialogue",
      contact: %{
        station: "sol:remote:venus",
        npc: "venus_auditor",
        topic: "following_money.account_confirmed"
      }
    },
    %{
      id: "obtain_refinery_log",
      evidence: "refinery_access_log",
      requires: ["confirm_account"],
      event: "settlement",
      contact: %{
        station: "sol:base:mercury",
        npc: "operations",
        topic: "following_money.refinery_access_log"
      }
    }
  ],
  turn_in: %{
    station: "sol:base:mercury",
    npc: "operations",
    topic: "following_money.refinery_access_log"
  },
  reward_credits: 500
}
