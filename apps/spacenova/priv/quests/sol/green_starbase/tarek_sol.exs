%{
  npc: "trade",
  station: "sol:starbase:green",
  name: "Tarek Sol",
  revision: 1,
  topics: [
    %{
      id: "following_money.clearing_counterparty",
      label: "Which operators offer access through that clearing house?",
      response: """
      The exchange directory lists three industrial operators offering schedule access through that clearing house. One is the Mercury refinery. Access processing is ordinary business. I can identify the operators, not who bought their schedules. For that, you need the auditor.
      """
    }
  ]
}
