defmodule SpaceNova.Quest.CatalogTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{Catalog, Loader}

  @root Path.expand("../../../priv/quests", __DIR__)

  setup do
    root = Path.join(System.tmp_dir!(), "quest-catalog-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(root) end)
    %{root: root}
  end

  test "invalid content while disabled leaves its supervised process alive and unpublished", %{
    root: root
  } do
    File.mkdir_p!(root)
    File.write!(Path.join(root, "bad.exs"), "%{")
    key = {__MODULE__, make_ref()}
    on_exit(fn -> :persistent_term.erase(key) end)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:ok, pid} = GenServer.start_link(Catalog, {root, false, key})
        assert Process.alive?(pid)
        assert :persistent_term.get(key, nil) == nil
        GenServer.stop(pid)
      end)

    assert log =~ "Quest catalog validation failed"
  end

  test "catalog accepts a known remote identity but rejects an impersonator", %{root: root} do
    File.cp_r!(@root, root)
    path = Path.join(root, "sol/venus/nadia_pell.exs")
    File.mkdir_p!(Path.dirname(path))

    assert {:ok, definition} = Loader.read(path)
    assert {:ok, catalog} = Catalog.build(root)
    assert Map.has_key?(catalog.registry, {definition.station, definition.npc})

    File.write!(path, inspect(%{definition | name: "Impersonator"}, limit: :infinity))
    assert {:error, {:unknown_roster_contact, _, _}} = Catalog.build(root)
  end

  test "discovers distinct missions and rejects topic reuse or duplicate identity", %{root: root} do
    File.cp_r!(@root, root)
    assert {:ok, original} = Catalog.build(root)
    mission = Enum.find(original.missions, &(&1.id == "sol.following_money.account_holder"))
    File.rm!(Path.join(root, "campaign/sol/following_money/mercury_ledger.exs"))
    File.rm!(Path.join(root, "campaign/sol/following_money/chain_of_custody.exs"))

    # Make a second valid mission using separate topic IDs at the same posts.
    for path <- Path.wildcard(Path.join(root, "sol/**/*.exs")) do
      assert {:ok, npc} = Loader.read(path)
      copied = Enum.map(npc.topics, &%{&1 | id: "quest.second." <> &1.id})

      File.write!(
        path,
        inspect(%{npc | topics: npc.topics ++ copied},
          limit: :infinity,
          printable_limit: :infinity
        )
      )
    end

    contact = fn ref -> %{ref | topic: "quest.second." <> ref.topic} end

    objectives =
      Enum.map(mission.objectives, fn objective ->
        objective = %{objective | contact: contact.(objective.contact)}

        case objective do
          %{fee: fee} -> %{objective | fee: %{fee | preview: contact.(fee.preview)}}
          _ -> objective
        end
      end)

    second = %{
      mission
      | id: mission.chapter <> ".second",
        title: "Second assignment",
        offer: contact.(mission.offer),
        accept: contact.(mission.accept),
        turn_in: contact.(mission.turn_in),
        objectives: objectives
    }

    path = Path.join(root, "campaign/sol/following_money/second.exs")

    write = fn candidate ->
      File.write!(path, inspect(candidate, limit: :infinity, printable_limit: :infinity))
    end

    requirement = %{
      mission_id: mission.id,
      chapter: mission.chapter,
      flags: Enum.map(mission.objectives, & &1.evidence),
      receipts: [mission.id]
    }

    second = %{second | prerequisite: requirement}
    write.(second)
    assert {:ok, catalog} = Catalog.build(root)
    assert length(catalog.missions) == 2
    assert map_size(catalog.index) == 8
    assert catalog.topics[mission.offer.topic] == mission
    assert catalog.topics[second.offer.topic] == second

    write.(%{second | prerequisite: %{requirement | flags: ["not_authored"]}})
    assert {:error, {:unknown_mission_evidence, _}} = Catalog.build(root)

    missing = mission.chapter <> ".missing"
    write.(%{second | prerequisite: %{requirement | mission_id: missing, receipts: [missing]}})
    assert {:error, {:unknown_or_ambiguous_mission_dependency, _}} = Catalog.build(root)

    write.(%{
      second
      | prerequisite: %{requirement | mission_id: second.id, receipts: [second.id]}
    })

    assert {:error, :cyclic_mission_dependency} = Catalog.build(root)

    write.(%{second | id: mission.id})
    assert {:error, :duplicate_mission_revision} = Catalog.build(root)
    write.(%{mission | id: second.id})
    assert {:error, {:duplicate_mission_topic, _}} = Catalog.build(root)
  end
end
