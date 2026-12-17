defmodule SpaceNova.World.SurfaceResearch do
  @moduledoc """
  The first portable research kit can be unfolded on supported ground within
  the Earth settlement. Its own salvaged cell powers the introductory bench
  experiments; it is not a placed/shared laboratory or an offline job.
  The serialized surface callback supplies the position, never the client.
  """
  alias Core.Industry.Anchor
  alias Core.Technology.{Catalog, StarterResearch}
  alias Core.Universe.{SurfaceCoordinates, SurfaceRegions}
  alias Core.World.CompiledSurface
  alias SpaceNova.{Repo, Research}
  alias SpaceNova.Research.PlayerTechnology
  alias SpaceNova.World.SurfaceGathering

  def bench(entries, facility_id \\ nil) do
    entries
    |> Enum.filter(fn entry ->
      entry.item_id == "basic_research_bench" and entry.quantity == 1 and
        entry.condition > 0 and is_nil(entry.slot) and
        (is_nil(facility_id) or facility_id == bench_id(entry))
    end)
    |> Enum.sort_by(& &1.id)
    |> List.first()
  end

  def bench_id(entry), do: "portable-bench:" <> entry.id

  def anchor(facts, entry) when not is_nil(entry) do
    with true <- SurfaceGathering.crafting_available?(facts),
         %{x: x, z: z} <- facts[:pilot],
         true <- max(abs(x), abs(z)) <= 70,
         true <- CompiledSurface.valid?(x, z),
         {:ok, y} <- CompiledSurface.ground(x, z),
         {:ok, region} <- SurfaceRegions.fetch(facts.region_id),
         {:ok, position} <- SurfaceCoordinates.advance(region.anchor, x, -z) do
      # The kit is unfolded at the pilot's verified local position and packed
      # away after the interaction. Region, revision and location are trusted.
      address = Map.put(position, :height_m, region.anchor.height_m + y)
      anchor = %Anchor{id: bench_id(entry), kind: :research_bench, address: address,
        radius_m: 1.0, height_tolerance_m: 0.1, revision: facts.surface_revision,
        commissioned: true, powered: true}
      {:ok, anchor, %{connected: true, ground_supported: true,
        revision: facts.surface_revision, position: address}}
    else
      _ -> {:error, :return_to_earth_settlement}
    end
  end
  def anchor(_, _), do: {:error, :basic_research_bench_required}

  def trial(user_id, id), do: Repo.get_by(PlayerTechnology, user_id: user_id, technology_id: id)

  def stage(nil), do: "start"
  def stage(%PlayerTechnology{status: "researched"}), do: "acquired"
  def stage(%PlayerTechnology{lifecycle_stage: stage}) when is_binary(stage), do: stage
  def stage(_), do: "unavailable"

  def proof(id, stage, anchor_id), do: "starter-v1:" <> id <> ":" <> stage <> ":" <> anchor_id

  def status(user_id, facts, entries) do
    knowledge = Research.knowledge(user_id)
    held = Enum.reduce(entries, %{}, fn entry, acc ->
      if is_nil(entry.slot) and entry.condition > 0,
        do: Map.update(acc, entry.item_id, entry.quantity, &(&1 + entry.quantity)), else: acc
    end)
    Map.new(StarterResearch.ids(), fn id ->
      row = trial(user_id, id)
      stage = stage(row)
      kit = bench(entries, if(row && stage != "acquired", do: row.facility_id, else: nil))
      result = with {:ok, definition} <- Catalog.fetch(id),
                    {:ok, action} <- StarterResearch.step(id, stage),
                    {:ok, _, _} <- anchor(facts, kit),
                    true <- not definition.retired and Catalog.satisfied?(definition.prerequisites, knowledge.researched),
                    true <- Enum.all?(definition.required_skills, fn {skill, level} -> Map.get(knowledge.skills, skill, 0) >= level end),
                    true <- Enum.all?(action.materials, fn {item, count} -> Map.get(held, item, 0) >= count end) do
        :ready
      else
        {:error, why} -> why
        _ -> :requirements_unmet
      end
      action = case StarterResearch.step(id, stage) do
        {:ok, step} ->
          inputs = Enum.map(Enum.sort(step.materials), fn {item, quantity} ->
            name = case Core.Inventory.Catalog.fetch(item) do
              {:ok, definition} -> definition.name
              _ -> item
            end
            %{name: name, held: Map.get(held, item, 0), quantity: quantity}
          end)
          %{stage: stage, label: step.label, inputs: inputs, ready: result == :ready,
            reason: Atom.to_string(result)}
        _ -> nil
      end
      {id, action}
    end)
  end
end
