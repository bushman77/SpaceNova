defmodule Core.Inventory.PersonalCraft do
  @moduledoc "Starter salvage recipes, including manually reworked polymer. No lab, research or power needed."
  alias Core.Capability.{Requirements, Step}
  alias Core.Inventory.{Catalog, Container, Entry, ItemDefinition}

  # The recipe group is UI metadata, independent of inventory category and settlement.
  @recipes [
    {"basic_polymer", "Basic Polymer", "materials", :material, nil, 100, 80,
     %{"polymer_scrap" => 1, "plant_fibre" => 1}},
    {"basic_power_pack", "Basic Power Pack", "power", :equipment, :power_pack, 1300, 700,
     %{"scrap_metal" => 3, "copper_wire" => 2, "salvaged_energy_cell" => 2, "basic_polymer" => 2}},
    {"basic_cutter", "Basic Cutter", "tools", :tool, nil, 900, 600,
     %{"scrap_metal" => 3, "plant_fibre" => 2, "polymer_scrap" => 1, "copper_wire" => 1}},
    {"basic_research_bench", "Basic Research Bench", "field_equipment", :equipment, nil, 2200, 1600,
     %{"scrap_metal" => 3, "branch" => 2, "copper_wire" => 1, "salvaged_energy_cell" => 1}},
    {"territorial_claim", "Territorial Claim", "field_equipment", :equipment, nil, 1600, 1200,
     %{"scrap_metal" => 3, "copper_wire" => 1, "basic_polymer" => 1, "salvaged_energy_cell" => 1}},
    {"construction_projector", "Construction Projector", "tools", :tool, nil, 1000, 700,
     %{"scrap_metal" => 2, "copper_wire" => 1, "basic_polymer" => 1}},
    {"fibre_wraps", "Fibre Wraps", "wearables", :equipment, :hands, 150, 300, %{"plant_fibre" => 4}},
    {"improvised_boots", "Improvised Boots", "wearables", :equipment, :feet, 180, 300,
     %{"plant_fibre" => 2, "polymer_scrap" => 1}},
    {"scrap_vest", "Scrap Vest", "wearables", :equipment, :body, 1500, 700,
     %{"scrap_metal" => 5, "plant_fibre" => 3}},
    {"utility_sling", "Utility Sling", "wearables", :equipment, :back, 250, 350,
     %{"plant_fibre" => 3, "branch" => 1}}
  ]

  def items do
    Enum.map(@recipes, fn {id, name, _group, category, slot, mass, volume, materials} ->
      %ItemDefinition{id: id, name: name, category: category, mass_g: mass, volume_ml: volume,
        stack_limit: if(category == :material, do: 100, else: 1),
        held_slots: if(id in ["basic_cutter", "construction_projector"], do: ["primary", "secondary"], else: []),
        requirements: %Requirements{id: id, category: category, slot: slot,
          manufacture: %Step{materials: materials}}}
    end)
  end

  def recipes(catalog) do
    Enum.flat_map(@recipes, fn {id, name, group, category, _, _, _, materials} ->
      if available?(id, category, materials, catalog) do
        inputs = materials |> Enum.sort() |> Enum.map(fn {key, quantity} ->
          {:ok, item} = Catalog.fetch(key, catalog)
          %{item_id: key, name: item.name, quantity: quantity}
        end)
        [%{id: id, name: name, group: group, inputs: inputs}]
      else
        []
      end
    end)
  end

  def craft(container, recipe_id, entry_id, catalog) do
    case Enum.find(@recipes, fn {id, _, _, _, _, _, _, _} -> id == recipe_id end) do
      {id, _, _, category, _, _, _, materials} ->
        if available?(id, category, materials, catalog) do
          entry = %Entry{id: entry_id, item_id: id, quantity: 1}
          with {:ok, remaining} <- Container.consume_materials(container, materials, catalog),
               {:ok, produced} <- Container.add(remaining, entry, catalog) do
            # Preserve existing stack identities when a new material is crafted.
            ordered = if category == :material,
              do: %{produced | entries: remaining.entries ++ [entry]},
              else: produced
            Container.compact_materials(ordered, catalog)
          end
        else
          {:error, :recipe_unavailable}
        end
      nil -> {:error, :recipe_unavailable}
    end
  end

  defp available?(id, category, materials, catalog) do
    match?({:ok, %{category: ^category, stack_limit: limit, requirements: %Requirements{manufacture: %Step{
      technologies: [], skills: skills, facility: nil, tools: [], materials: ^materials
    }}}} when map_size(skills) == 0 and (limit == 1 or category == :material), Catalog.fetch(id, catalog)) and
      Enum.all?(materials, fn {key, _} ->
        match?({:ok, %{category: :material}}, Catalog.fetch(key, catalog))
      end)
  end
end
