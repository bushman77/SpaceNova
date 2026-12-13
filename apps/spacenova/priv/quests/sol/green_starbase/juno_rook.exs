%{
  npc: "missions",
  station: "sol:starbase:green",
  name: "Juno Rook",
  revision: 1,
  topics: [
    %{
      id: "following_money.offer_account_holder",
      label: "About the clearing account",
      response: """
      A clearing account paid to process access to your route. Tarek can identify the operators offering schedule access through that clearing house. Sera can demonstrate how a normal depot record is released. Three hundred credits gross for both records. Sera's forty-credit fee comes out of your budget, or Helios advances it against your reward.
      """
    },
    %{
      id: "following_money.accept_account_holder",
      label: "Accept the audit",
      response: "Speak to Tarek Sol and Sera Vale at Green Starbase."
    },
    %{
      id: "following_money.report_account_holder",
      label: "Report the billing records",
      response: """
      That fee tells us how the mechanism works, not whether our depot was involved in the original purchase. Tarek has given us three places to look. No one is cleared and no one is accused. Mercury's operations office may have an independent record of when that access was used.
      """
    },
    %{
      id: "following_money.offer_mercury_ledger",
      label: "The Mercury ledger",
      response: """
      Two stops. Nadia Pell certified the original audit, so she can tell you what that charge actually bought. Then Mercury. Dock at the forward base and ask the operations supervisor for the operational access log. Five hundred credits when you have the log. I want what his records say, not what he thinks I want to hear.
      """
    },
    %{
      id: "following_money.accept_mercury_ledger",
      label: "Accept the assignment — 500 credits",
      response: "Travel to Venus and contact Nadia Pell through local ship communications."
    },
    %{
      id: "following_money.deliver_ledger",
      label: "Deliver the Mercury ledger",
      response: """
      Standing access, three operators, most of a year. Mercury confirms the access was actually used. And that onward instruction has no matching refinery dispatch. Someone could be assembling a map of freight movements, but we don't know why.

      I still can't identify the account's owner. Dask's extract identifies a Jovian contractor and its registered handling point. We don't know whether it was paid or whether anything actually moved there. Seven hundred credits, and Dask's name stays off the circulated summary. I'll retain the signed source privately so the evidence remains verifiable.

      Rest. Then we talk about what's moving through Jupiter.
      """
    }
  ]
}
