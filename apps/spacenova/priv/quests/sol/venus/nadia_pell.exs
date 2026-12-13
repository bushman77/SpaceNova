%{
  npc: "venus_auditor",
  station: "sol:remote:venus",
  name: "Nadia Pell",
  revision: 1,
  topics: [
    %{
      id: "following_money.account_confirmed",
      label: "Ask what VX-204 purchased",
      response: """
      I wondered whether you'd come back about that. The charge wasn't for a copy of a document. It was for processing access to a schedule — the right to be told when something moves, for a defined period. People buy it legitimately all the time: insurers, hauliers, port agents.

      The same masked purchasing account has bought standing schedule access from three operators across most of a year. VX-204 is one transaction, not the account number. I'll certify the correlation and give you the authorization reference for Mercury. It establishes repeated purchases, not their purpose or who owns the account.
      """
    }
  ]
}
