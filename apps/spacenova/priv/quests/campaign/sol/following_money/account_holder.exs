# Design data only. Loading this file does not activate the mission.
%{
  id: "sol.following_money.account_holder",
  chapter: "sol.following_money",
  revision: 1,
  title: "The Account Holder",
  presentation: %{
    chapter_title: "Following the Money",
    speaker: "Juno Rook",
    station: "Green Starbase Mission Office",
    available: %{
      text: "We have a lead on the clearing account. Ask me about the audit.",
      objective: "Speak to Juno Rook and accept the audit"
    },
    active: %{
      text: "Tarek and Sera have the records we need. Bring both back to me.",
      objective: "Collect the outstanding commercial and depot records"
    },
    ready: %{
      text: "Both records are ready. Report your findings so we can settle the assignment.",
      objective: "Return to Juno Rook and report the billing records"
    },
    completed: %{
      text: "Your billing records are secured and your payment is settled. I'll be in touch when the next assignment is ready.",
      objective: "The Account Holder complete. Await the next assignment from Juno Rook"
    }
  },
  prerequisite: %{
    chapter: "sol.leaked_routes",
    flags: [
      "station_distribution", "exchange_reference", "dispatch_original",
      "clearing_audit", "intercept_resolved", "case_delivered"
    ],
    receipts: [
      "sol.leaked_routes.station_records",
      "sol.leaked_routes.follow_the_copy",
      "sol.leaked_routes.secure_record"
    ]
  },
  offer: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.offer_account_holder"
  },
  accept: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.accept_account_holder"
  },
  objectives: [
    %{
      id: "collect_clearing_counterparty",
      evidence: "clearing_counterparty",
      requires: [],
      event: "dialogue",
      contact: %{
        station: "sol:starbase:green",
        npc: "trade",
        topic: "following_money.clearing_counterparty"
      }
    },
    %{
      id: "collect_depot_consignment",
      evidence: "depot_consignment",
      requires: [],
      event: "fee_confirmed",
      contact: %{
        station: "sol:starbase:green",
        npc: "resupply",
        topic: "following_money.confirm_depot_fee"
      },
      fee: %{
        credits: 40,
        insufficient_funds: "advance",
        preview: %{
          station: "sol:starbase:green",
          npc: "resupply",
          topic: "following_money.depot_consignment"
        }
      }
    }
  ],
  turn_in: %{
    station: "sol:starbase:green",
    npc: "missions",
    topic: "following_money.report_account_holder"
  },
  reward_credits: 300
}
