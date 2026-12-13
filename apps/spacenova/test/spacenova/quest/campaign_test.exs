defmodule SpaceNova.Quest.CampaignTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{Campaign, Loader, Registry}

  @root Path.expand("../../../priv/quests", __DIR__)
  @mission_path Path.join(@root, "campaign/sol/following_money/account_holder.exs")

  setup do
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, mission} = Loader.read_campaign(@mission_path, registry)
    %{registry: registry, mission: mission}
  end

  test "loads the authored mission without treating campaign files as NPCs", context do
    %{registry: registry, mission: mission} = context
    assert map_size(registry) == 5
    assert mission.id == "sol.following_money.account_holder"
    assert mission.reward_credits == 300
    assert mission.prerequisite.chapter == "sol.leaked_routes"
    assert length(mission.prerequisite.receipts) == 3
    assert Enum.all?(mission.objectives, &(&1.requires == []))
  end

  test "settlement objective must be the unique final hand-in and depend on every earlier objective", ctx do
    path = Path.join(@root, "campaign/sol/following_money/mercury_ledger.exs")
    assert {:ok, mission} = Loader.read_campaign(path, ctx.registry)
    [first, final] = mission.objectives
    assert Campaign.settlement_objective(mission) == final
    assert :ok = Campaign.validate(mission, ctx.registry)

    assert {:error, :invalid_settlement_objective} =
             Campaign.validate(%{mission | objectives: [first, %{final | requires: []}]}, ctx.registry)

    assert {:error, :invalid_settlement_objective} =
             Campaign.validate(%{mission | turn_in: first.contact}, ctx.registry)
  end

  test "offer, acceptance and hand-in resolve to distinct NPC topics", context do
    %{registry: registry, mission: mission} = context

    assert {:ok, _} =
             Registry.topic(
               registry,
               mission.offer.station,
               mission.offer.npc,
               mission.offer.topic
             )

    assert mission.offer != mission.accept
    assert mission.accept != mission.turn_in
    assert :ok = Campaign.validate(mission, registry)

    assert {:error, :duplicate_binding} =
             Campaign.validate(%{mission | accept: mission.offer}, registry)
  end

  test "rejects an incorrect station or missing topic", context do
    %{registry: registry, mission: mission} = context
    offer = %{mission.offer | station: "sol:base:mercury"}
    accept = %{mission.accept | station: "sol:base:mercury"}

    assert {:error, {:unknown_topic, ^offer}} =
             Campaign.validate(%{mission | offer: offer, accept: accept}, registry)

    missing = %{mission.turn_in | topic: "does_not_exist"}

    assert {:error, {:unknown_topic, ^missing}} =
             Campaign.validate(%{mission | turn_in: missing}, registry)
  end

  test "rejects duplicate objective IDs and evidence", context do
    %{registry: registry, mission: mission} = context
    [first, second] = mission.objectives

    assert {:error, :duplicate_objective} =
             Campaign.validate(
               %{mission | objectives: [first, %{second | id: first.id}]},
               registry
             )

    assert {:error, :duplicate_evidence} =
             Campaign.validate(
               %{mission | objectives: [first, %{second | evidence: first.evidence}]},
               registry
             )
  end

  test "validates ordered dependencies and rejects unknown or cyclic graphs", context do
    %{registry: registry, mission: mission} = context
    [first, second] = mission.objectives
    ordered = %{second | requires: [first.id]}

    assert :ok = Campaign.validate(%{mission | objectives: [ordered, first]}, registry)

    assert {:error, :unknown_dependency} =
             Campaign.validate(
               %{mission | objectives: [%{first | requires: ["missing"]}, second]},
               registry
             )

    assert {:error, :cyclic_dependency} =
             Campaign.validate(
               %{mission | objectives: [%{first | requires: [second.id]}, ordered]},
               registry
             )

    assert {:error, :cyclic_dependency} =
             Campaign.validate(
               %{mission | objectives: [%{first | requires: [first.id]}, second]},
               registry
             )
  end

  test "fee preview is distinct from confirmation and gross reward covers the fee", context do
    %{registry: registry, mission: mission} = context
    [first, second] = mission.objectives

    assert second.event == "fee_confirmed"
    assert second.fee.credits == 40
    assert second.fee.insufficient_funds == "advance"
    assert second.contact != second.fee.preview

    same_topic = %{second | fee: %{second.fee | preview: second.contact}}

    assert {:error, :duplicate_binding} =
             Campaign.validate(%{mission | objectives: [first, same_topic]}, registry)

    assert {:error, :fee_exceeds_reward} =
             Campaign.validate(%{mission | reward_credits: 39}, registry)
  end

  test "rejects unrecognized events, fee policies and acceptance contacts", context do
    %{registry: registry, mission: mission} = context
    [first, second] = mission.objectives

    assert {:error, :invalid_objective} =
             Campaign.validate(
               %{mission | objectives: [%{first | event: "client_claim"}, second]},
               registry
             )

    invalid_fee = %{second | fee: %{second.fee | insufficient_funds: "negative_balance"}}

    assert {:error, :invalid_objective} =
             Campaign.validate(%{mission | objectives: [first, invalid_fee]}, registry)

    assert {:error, :accept_contact_mismatch} =
             Campaign.validate(%{mission | accept: first.contact}, registry)
  end

  test "presentation requires exact nonempty phase prompts and labels", %{
    mission: mission,
    registry: registry
  } do
    invalid = [
      Map.delete(mission.presentation, :ready),
      Map.put(mission.presentation, :speaker, ""),
      Map.put(mission.presentation, :active, %{text: "Only text"}),
      Map.put(mission.presentation, :extra, "unsupported")
    ]

    for content <- invalid do
      assert {:error, :invalid_presentation} =
               Campaign.validate(%{mission | presentation: content}, registry)
    end
  end

  test "rejects invalid prerequisite and unknown mission keys", context do
    %{registry: registry, mission: mission} = context
    prerequisite = %{mission.prerequisite | receipts: []}

    assert {:error, :invalid_prerequisite} =
             Campaign.validate(%{mission | prerequisite: prerequisite}, registry)

    assert {:error, :invalid_mission} =
             Campaign.validate(Map.put(mission, :callback, "arbitrary"), registry)
  end
end
