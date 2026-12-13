%{
  npc: "resupply",
  station: "sol:starbase:green",
  name: "Sera Vale",
  revision: 1,
  topics: [
    %{
      id: "following_money.depot_consignment",
      label: "Request the depot record",
      response: """
      The exchange won't release this depot record for an outside inquiry without an access-processing charge. Forty credits. Same kind of charge, same clearing house, but a separate transaction in your name. If you can't cover it, Rook's budget will advance it.
      """
    },
    %{
      id: "following_money.confirm_depot_fee",
      label: "Confirm the forty-credit fee",
      response: """
      Here's the paperwork. That's your transaction, not VX-204. Nothing exotic about the fee. Ordinary business can produce the same kind of entry; the interesting part is whether somebody keeps buying the same access.
      """
    }
  ]
}
