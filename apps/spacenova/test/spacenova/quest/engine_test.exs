defmodule SpaceNova.Quest.EngineTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{Engine, Event, Loader, Router, State}

  @root Path.expand("../../../priv/quests", __DIR__)
  @mission_path Path.join(@root, "campaign/sol/following_money/account_holder.exs")

  setup do
    assert {:ok, registry} = Loader.load(@root)
    assert {:ok, mission} = Loader.read_campaign(@mission_path, registry)
    assert {:ok, state} = State.new(mission, 42)

    facts = %{
      pilot_id: 42,
      prerequisite: %{
        chapter: mission.prerequisite.chapter,
        complete: true,
        step: 10,
        skipped: false,
        flags: Map.new(mission.prerequisite.flags, &{&1, true}),
        receipts: mission.prerequisite.receipts
      },
      credit_balance: 500
    }

    [tarek, sera] = mission.objectives
    %{registry: registry, mission: mission, state: state, facts: facts, tarek: tarek, sera: sera}
  end

  defp event(mission, kind, contact, id, overrides \\ []) do
    attrs = [
      id: id,
      kind: kind,
      pilot_id: 42,
      mission_id: mission.id,
      revision: mission.revision,
      system_id: "sol",
      contact: contact
    ]

    struct!(Event, Keyword.merge(attrs, overrides))
  end

  defp accept(ctx) do
    e = event(ctx.mission, :accept, ctx.mission.accept, "accept")
    assert {:ok, state, []} = Engine.apply(ctx.mission, ctx.state, e, ctx.facts)
    assert state.status == :active
    state
  end

  defp finish_tarek(ctx, state) do
    e = event(ctx.mission, :dialogue, ctx.tarek.contact, "tarek")
    assert {:ok, next, []} = Engine.apply(ctx.mission, state, e)
    next
  end

  defp finish_sera(ctx, state, balance) do
    e = event(ctx.mission, :fee_confirmed, ctx.sera.contact, "sera")

    assert {:ok, next, [fee]} =
             Engine.apply(ctx.mission, state, e, %{pilot_id: 42, credit_balance: balance})

    {next, fee}
  end

  defp turn_in(ctx, state) do
    e = event(ctx.mission, :turn_in, ctx.mission.turn_in, "turn-in")
    assert {:ok, next, [reward]} = Engine.apply(ctx.mission, state, e)
    assert next.status == :completed
    {next, reward}
  end

  test "offer and decline are read-only; objectives require acceptance", ctx do
    for {kind, contact} <- [
          {:offer, ctx.mission.offer},
          {:decline, ctx.mission.offer},
          {:dialogue, ctx.tarek.contact},
          {:fee_confirmed, ctx.sera.contact},
          {:turn_in, ctx.mission.turn_in}
        ] do
      e = event(ctx.mission, kind, contact, "unaccepted")
      assert :ignored = Engine.apply(ctx.mission, ctx.state, e, ctx.facts)
    end

    assert ctx.state.status == :available
    assert MapSet.size(ctx.state.processed) == 0
  end

  test "acceptance requires completed unskipped chapter, all flags and all receipts", ctx do
    e = event(ctx.mission, :accept, ctx.mission.accept, "accept")
    p = ctx.facts.prerequisite

    for wrong <- [
          %{p | chapter: "other"},
          %{p | complete: false, step: 9},
          %{p | skipped: true},
          %{p | flags: %{}},
          %{p | flags: Map.put(p.flags, hd(ctx.mission.prerequisite.flags), false)},
          %{p | receipts: tl(p.receipts)}
        ] do
      assert :ignored =
               Engine.apply(ctx.mission, ctx.state, e, %{ctx.facts | prerequisite: wrong})
    end

    assert :ignored = Engine.apply(ctx.mission, ctx.state, e)
    assert :ignored = Engine.apply(ctx.mission, ctx.state, e, %{ctx.facts | pilot_id: 43})
    assert accept(ctx).status == :active
  end

  test "legacy chapter completion is independent of its terminal step number", ctx do
    p = %{ctx.facts.prerequisite | step: 15, complete: true}
    e = event(ctx.mission, :accept, ctx.mission.accept, "accept-later-step")

    assert {:ok, %State{status: :active}, []} =
             Engine.apply(ctx.mission, ctx.state, e, %{ctx.facts | prerequisite: p})
  end

  test "scripted prerequisite requires exact predecessor, evidence and receipt", ctx do
    requirement = %{
      mission_id: ctx.mission.id,
      chapter: ctx.mission.chapter,
      flags: ["clearing_counterparty", "depot_consignment"],
      receipts: [ctx.mission.id]
    }

    facts = %{
      mission_id: ctx.mission.id,
      chapter: ctx.mission.chapter,
      complete: true,
      flags: Map.new(requirement.flags, &{&1, true}),
      receipts: requirement.receipts
    }

    assert Engine.eligible?(requirement, facts)
    refute Engine.eligible?(requirement, Map.delete(facts, :mission_id))
    refute Engine.eligible?(requirement, %{facts | mission_id: "other"})
    refute Engine.eligible?(requirement, %{facts | complete: false})
    refute Engine.eligible?(requirement, %{facts | flags: %{}})
    refute Engine.eligible?(requirement, %{facts | receipts: []})
  end

  test "wrong acceptance topic and repeat acceptance are ignored", ctx do
    wrong = event(ctx.mission, :accept, ctx.mission.offer, "wrong")
    assert :ignored = Engine.apply(ctx.mission, ctx.state, wrong, ctx.facts)
    active = accept(ctx)
    repeated = event(ctx.mission, :accept, ctx.mission.accept, "accept-again")
    assert :ignored = Engine.apply(ctx.mission, active, repeated, ctx.facts)
  end

  test "parallel objectives and direct payment yield a 300-credit gross receipt", ctx do
    active = accept(ctx)
    {next, fee} = finish_sera(ctx, active, 500)
    assert fee == %{kind: :fee, objective_id: ctx.sera.id, mode: :debit, credits: 40}
    assert MapSet.member?(next.evidence, "depot_consignment")
    next = finish_tarek(ctx, next)
    assert next.completed == MapSet.new([ctx.tarek.id, ctx.sera.id])
    assert next.evidence == MapSet.new(["clearing_counterparty", "depot_consignment"])
    {complete, reward} = turn_in(ctx, next)

    assert reward == %{
             kind: :reward,
             reward_id: ctx.mission.id,
             gross_credits: 300,
             advance_offset: 0,
             credited_credits: 300
           }

    assert 500 - fee.credits + reward.credited_credits == 760
    assert MapSet.size(complete.processed) == 4
  end

  test "balances below forty advance the full fee and credit 260 at hand-in", ctx do
    for balance <- [0, 39] do
      active = ctx |> accept() |> then(&finish_tarek(ctx, &1))
      {next, fee} = finish_sera(ctx, active, balance)
      assert fee == %{kind: :fee, objective_id: ctx.sera.id, mode: :advance, credits: 40}
      {_complete, reward} = turn_in(ctx, next)
      assert reward.gross_credits == 300
      assert reward.advance_offset == 40
      assert reward.credited_credits == 260
      assert balance + reward.credited_credits == balance + 260
    end
  end

  test "exactly forty credits uses direct payment", ctx do
    {_next, fee} = finish_sera(ctx, accept(ctx), 40)
    assert fee.mode == :debit
  end

  test "fee preview cannot pay and confirmation needs authoritative account facts", ctx do
    active = accept(ctx)

    for {kind, contact} <- [
          {:fee_preview, ctx.sera.fee.preview},
          {:dialogue, ctx.sera.fee.preview},
          {:fee_confirmed, ctx.sera.fee.preview},
          {:dialogue, ctx.sera.contact}
        ] do
      assert :ignored =
               Engine.apply(
                 ctx.mission,
                 active,
                 event(ctx.mission, kind, contact, "preview"),
                 ctx.facts
               )
    end

    confirmation = event(ctx.mission, :fee_confirmed, ctx.sera.contact, "confirm")

    for facts <- [%{}, %{pilot_id: 42, credit_balance: -1}, %{pilot_id: 43, credit_balance: 500}] do
      assert :ignored = Engine.apply(ctx.mission, active, confirmation, facts)
    end

    assert active.funding == %{}
  end

  test "premature hand-in and duplicate events or objectives never grant extra effects", ctx do
    active = accept(ctx)
    hand_in = event(ctx.mission, :turn_in, ctx.mission.turn_in, "early")
    assert :ignored = Engine.apply(ctx.mission, active, hand_in)
    next = finish_tarek(ctx, active)
    assert :ignored = Engine.apply(ctx.mission, next, hand_in)

    for id <- ["tarek", "tarek-again"] do
      assert :ignored =
               Engine.apply(
                 ctx.mission,
                 next,
                 event(ctx.mission, :dialogue, ctx.tarek.contact, id)
               )
    end

    # A consumed event ID cannot advance a different objective.
    reused = event(ctx.mission, :fee_confirmed, ctx.sera.contact, "tarek")
    assert :ignored = Engine.apply(ctx.mission, next, reused, ctx.facts)
    {next, _fee} = finish_sera(ctx, next, 500)

    for id <- ["sera", "sera-again"] do
      assert :ignored =
               Engine.apply(
                 ctx.mission,
                 next,
                 event(ctx.mission, :fee_confirmed, ctx.sera.contact, id),
                 ctx.facts
               )
    end

    {complete, _reward} = turn_in(ctx, next)

    for id <- ["turn-in", "turn-in-again"] do
      assert :ignored =
               Engine.apply(
                 ctx.mission,
                 complete,
                 event(ctx.mission, :turn_in, ctx.mission.turn_in, id)
               )
    end
  end

  test "ordered objective dependencies are honored", ctx do
    ordered = %{ctx.sera | requires: [ctx.tarek.id]}
    mission = %{ctx.mission | objectives: [ordered, ctx.tarek]}
    ctx = %{ctx | mission: mission, sera: ordered}
    active = accept(ctx)
    e = event(mission, :fee_confirmed, ordered.contact, "sera")
    assert :ignored = Engine.apply(mission, active, e, ctx.facts)
    {next, _fee} = finish_sera(ctx, finish_tarek(ctx, active), 500)
    assert MapSet.size(next.completed) == 2
  end

  test "wrong pilot, mission, revision, station, contact, topic or system cannot advance", ctx do
    active = accept(ctx)

    for overrides <- [
          [pilot_id: 43],
          [mission_id: "other"],
          [revision: 2],
          [system_id: "alpha_centauri"],
          [contact: %{ctx.tarek.contact | station: "sol:base:mercury"}],
          [contact: %{ctx.tarek.contact | npc: "operations"}],
          [contact: %{ctx.tarek.contact | topic: "greeting"}],
          [id: ""]
        ] do
      e = event(ctx.mission, :dialogue, ctx.tarek.contact, "wrong", overrides)
      assert :ignored = Engine.apply(ctx.mission, active, e)
    end

    assert :ignored =
             Engine.apply(
               %{ctx.mission | revision: 2},
               active,
               event(ctx.mission, :dialogue, ctx.tarek.contact, "tarek")
             )

    assert :ignored = Engine.apply(ctx.mission, active, %{kind: :dialogue})
  end

  test "geographic scope and once-only identity are independent of revision", ctx do
    assert ctx.state.scope == {:system, "sol"}
    assert {:ok, global} = State.new(ctx.mission, 42, :global)
    assert {:ok, station} = State.new(ctx.mission, 42, {:station, "sol:base:mercury"})
    e = event(ctx.mission, :accept, ctx.mission.accept, "accept")
    assert {:ok, _, []} = Engine.apply(ctx.mission, global, e, ctx.facts)
    assert :ignored = Engine.apply(ctx.mission, station, e, ctx.facts)
    assert {:error, :invalid_scope} = State.new(ctx.mission, 42, {:region, "unsupported"})
    assert {:error, :invalid_instance} = State.new(ctx.mission, 0)

    assert {:ok, newer} = State.new(%{ctx.mission | revision: 2}, 42)
    assert State.key(ctx.state) == State.key(newer)
  end

  test "router indexes only verified mutation bindings and looks up the owning instance", ctx do
    assert {:ok, router} = Router.new([ctx.mission], ctx.registry)
    assert map_size(router) == 4
    states = %{State.key(ctx.state) => ctx.state}
    accept = event(ctx.mission, :accept, ctx.mission.accept, "accept")
    assert {:ok, ctx.mission, ctx.state} == Router.route(router, accept, states)

    offer = event(ctx.mission, :offer, ctx.mission.offer, "offer")
    assert :ignored = Router.route(router, offer, states)
    assert :ignored = Router.route(router, %{accept | pilot_id: 43}, states)
    assert :ignored = Router.route(router, %{accept | revision: 2}, states)
    assert :ignored = Router.route(router, accept, %{})

    assert :ignored =
             Router.route(router, accept, %{
               State.key(ctx.state) => %{ctx.state | status: :completed}
             })

    assert {:error, :duplicate_mission_revision} =
             Router.new([ctx.mission, ctx.mission], ctx.registry)

    assert {:error, :invalid_mission} = Router.new([%{}], ctx.registry)
  end
end
