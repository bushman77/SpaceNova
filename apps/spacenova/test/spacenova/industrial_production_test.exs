defmodule SpaceNova.IndustrialProductionTest do
  use SpaceNova.DataCase, async: true
  import SpaceNova.AccountsFixtures

  alias Core.Capability.{Requirements, Step}
  alias Core.Industry.{Anchor, Recipe}
  alias Core.Inventory.ItemDefinition
  alias Core.Universe.SurfaceCoordinates
  alias SpaceNova.IndustrialInventory, as: Inventory

  defp item(id) do
    %ItemDefinition{
      id: id, name: id, category: :material, mass_g: 100, volume_ml: 100,
      stack_limit: 10, requirements: %Requirements{id: id, category: :material}
    }
  end

  setup do
    pilot = player_account_fixture()
    {:ok, input} = Inventory.provision(pilot.id, "industrial", "test-input", 1000, 1000)
    {:ok, output} = Inventory.provision(pilot.id, "industrial", "test-output", 1000, 1000)
    opts = [catalog: [item("ore"), item("alloy")]]
    {:ok, _} = Inventory.grant(pilot.id, input.id, "ore", 5, "source", opts)
    {:ok, address} = SurfaceCoordinates.from_lat_lon("earth", 45, -110)

    anchor = %Anchor{id: "test-refinery", kind: :refinery, address: address,
      radius_m: 5, height_tolerance_m: 2, revision: "test", commissioned: true, powered: true}

    facts = %{revision: "test", position: address, connected: true, ground_supported: true}
    recipe = %Recipe{id: "test-refine", outputs: %{"alloy" => 2},
      requirements: %Requirements{id: "test-refine", category: :process,
        manufacture: %Step{facility: :refinery, materials: %{"ore" => 3}}}}

    %{pilot: pilot, input: input, output: output, opts: opts,
      anchor: anchor, facts: facts, recipe: recipe}
  end

  test "settlement consumes and produces once, with durable attribution", c do
    args = [c.pilot.id, c.input.id, c.output.id, c.recipe, c.anchor, c.facts, "job", c.opts]
    assert {:ok, job} = apply(Inventory, :queue_production, args)
    assert {:ok, %{id: id}} = apply(Inventory, :queue_production, args)
    assert id == job.id
    assert {:ok, %{entries: [%{quantity: 5}]}} = Inventory.snapshot(c.pilot.id, c.input.id)

    assert {:error, :facility_unavailable} =
      Inventory.settle_production(c.pilot.id, id, c.recipe, c.anchor,
        %{c.facts | connected: false}, c.opts)

    assert {:ok, {:settled, settled}} =
      Inventory.settle_production(c.pilot.id, id, c.recipe, c.anchor, c.facts, c.opts)
    assert [%{"item_id" => "alloy", "quantity" => 2}] = settled.result["produced"]

    assert {:ok, {:already_settled, _}} =
      Inventory.settle_production(c.pilot.id, id, c.recipe, c.anchor, c.facts, c.opts)

    assert {:ok, %{entries: [%{quantity: 2}]}} = Inventory.snapshot(c.pilot.id, c.input.id)
    assert {:ok, %{entries: [%{quantity: 2}]}} = Inventory.snapshot(c.pilot.id, c.output.id)
  end

  test "cancelling leaves inputs untouched and prevents settlement", c do
    assert {:ok, job} =
      Inventory.queue_production(c.pilot.id, c.input.id, c.output.id,
        c.recipe, c.anchor, c.facts, "cancel-job", c.opts)

    assert {:ok, %{status: "cancelled"}} = Inventory.cancel_production(c.pilot.id, job.id)
    assert {:error, :job_not_queued} =
      Inventory.settle_production(c.pilot.id, job.id, c.recipe, c.anchor, c.facts, c.opts)
    assert {:ok, %{entries: [%{quantity: 5}]}} = Inventory.snapshot(c.pilot.id, c.input.id)
  end
end
