defmodule SpaceNova.Quest.LoaderTest do
  use ExUnit.Case, async: true

  alias SpaceNova.Quest.{Definition, Loader, Registry}

  @definition %{
    station: "sol:base:mercury",
    npc: "operations",
    name: "Orin Dask",
    revision: 1,
    topics: [%{id: "refinery", label: "What does the refinery produce?", response: "Rare ores."}]
  }

  setup do
    root = Path.join(System.tmp_dir!(), "spacenova-quest-#{System.unique_integer([:positive])}")
    File.mkdir_p!(root)
    on_exit(fn -> File.rm_rf!(root) end)
    %{root: root}
  end

  test "loads a literal script and looks up its station-scoped topic", %{root: root} do
    path = Path.join(root, "sol/mercury/orin_dask.exs")
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, inspect(@definition))

    assert {:ok, registry} = Loader.load(root)
    assert {:ok, @definition} == Registry.fetch(registry, "sol:base:mercury", "operations")

    assert {:ok, %{response: "Rare ores."}} =
             Registry.topic(registry, "sol:base:mercury", "operations", "refinery")

    assert :error = Registry.fetch(registry, "sol:base:venus", "operations")
    assert :error = Registry.topic(registry, "sol:base:mercury", "operations", "unknown")
  end

  test "identical local contact IDs at different stations are allowed" do
    other = %{@definition | station: "sol:base:venus", name: "Other supervisor"}
    assert {:ok, registry} = Registry.new([@definition, other])
    assert {:ok, ^other} = Registry.fetch(registry, other.station, other.npc)
  end

  test "duplicate station/contact identity rejects the whole registry" do
    assert {:error, {:duplicate_npc, {"sol:base:mercury", "operations"}}} =
             Registry.new([@definition, @definition])
  end

  test "duplicate topic IDs and unknown fields are rejected" do
    assert {:error, :duplicate_topic} =
             Definition.validate(%{
               @definition
               | topics: @definition.topics ++ @definition.topics
             })

    assert {:error, :invalid_definition} =
             Definition.validate(Map.put(@definition, :effect, "pay"))

    assert {:error, :invalid_identity} = Definition.validate(%{@definition | station: " "})
    assert {:error, :invalid_topic} = Definition.validate(%{@definition | topics: [%{}]})
  end

  test "refuses executable code without running it", %{root: root} do
    marker = Path.join(root, "executed")
    path = Path.join(root, "bad.exs")
    File.write!(path, "File.write!(#{inspect(marker)}, \"bad\")")
    assert {:error, {^path, _}} = Loader.read(path)
    refute File.exists?(marker)
  end

  test "rejects embedded calls and duplicate literal keys", %{root: root} do
    path = Path.join(root, "bad.exs")
    File.write!(path, ~S|%{npc: "operations", station: String.trim(" mercury ")}|)
    assert {:error, {^path, _}} = Loader.read(path)
    File.write!(path, ~S|%{npc: "operations", npc: "missions"}|)
    assert {:error, {^path, :duplicate_key}} = Loader.read(path)
  end

  test "invalid file fails the candidate without altering the previous snapshot", %{root: root} do
    File.write!(Path.join(root, "valid.exs"), inspect(@definition))
    assert {:ok, old} = Loader.load(root)
    path = Path.join(root, "bad.exs")
    File.write!(path, "%{")
    assert {:error, {^path, _}} = Loader.load(root)
    assert {:ok, @definition} == Registry.fetch(old, "sol:base:mercury", "operations")
  end

  test "unknown literal keys are reported by name without interning arbitrary atoms", %{
    root: root
  } do
    path = Path.join(root, "bad.exs")
    File.write!(path, inspect(Map.put(@definition, :effect, "pay")))
    assert {:error, {^path, {:unknown_content_key, :effect}}} = Loader.read(path)

    key = "quest_unknown_" <> Integer.to_string(System.unique_integer([:positive]))
    File.write!(path, "%{" <> key <> ": 1}")
    assert {:error, {^path, reason}} = Loader.read(path)
    assert inspect(reason) =~ key
    assert_raise ArgumentError, fn -> String.to_existing_atom(key) end
  end

  test "empty directory does not publish an empty candidate", %{root: root} do
    assert {:error, :no_definitions} = Loader.load(root)
  end
end
