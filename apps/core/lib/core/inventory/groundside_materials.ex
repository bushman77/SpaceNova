defmodule Core.Inventory.GroundsideMaterials do
  @moduledoc "Provisional material definitions for the first Earth gathering slice."
  alias Core.Capability.Requirements
  alias Core.Inventory.ItemDefinition

  def all do
    [
      {"plant_fibre", "Plant fibre", 50, 150},
      {"scrap_metal", "Scrap metal", 300, 100},
      {"granite", "Granite", 500, 200},
      {"iron_ore", "Iron ore", 650, 230},
      {"polymer_scrap", "Polymer scrap", 80, 150},
      {"branch", "Branch", 150, 300},
      {"copper_wire", "Copper wire", 50, 30},
      {"salvaged_energy_cell", "Salvaged energy cell", 200, 100}
    ]
    |> Enum.map(fn {id, name, mass, volume} ->
      %ItemDefinition{
        id: id, name: name, category: :material, mass_g: mass, volume_ml: volume,
        stack_limit: 100, requirements: %Requirements{id: id, category: :material}
      }
    end)
  end
end
