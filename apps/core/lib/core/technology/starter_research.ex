defmodule Core.Technology.StarterResearch do
  @moduledoc """
  Deliberately small, material-backed introductory experiments. Steps are
  server-authored and ordered, not a client-supplied event or proof.
  """
  @plans %{
    "engineering.foundation" => %{
      evidence: "earth.workshop_reference",
      discipline: :mechanical_engineering,
      steps: %{
        "start" => {"Read workshop reference", %{}},
        "analysis" => {"Analyze scrap sample", %{"scrap_metal" => 1}},
        "prototype" => {"Assemble test joint", %{"scrap_metal" => 1, "branch" => 1}},
        "validation" => {"Validate test joint", %{}}
      }
    },
    "construction.basic_masonry" => %{
      evidence: "earth.granite_sample",
      discipline: :construction,
      steps: %{
        "start" => {"Collect granite sample", %{"granite" => 1}},
        "analysis" => {"Analyze granite sample", %{}},
        "prototype" => {"Assemble stone joint", %{"granite" => 2}},
        "validation" => {"Validate stone joint", %{}}
      }
    }
  }
  @events %{"analysis" => :sample_analyzed, "prototype" => :prototype_built,
    "validation" => :prototype_validated}

  def ids, do: Map.keys(@plans)
  def plan(id), do: Map.fetch(@plans, id)
  def event(stage), do: Map.fetch(@events, stage)

  def step(id, stage) do
    with {:ok, plan} <- plan(id), {:ok, {label, materials}} <- Map.fetch(plan.steps, stage) do
      {:ok, %{label: label, materials: materials}}
    else
      _ -> {:error, :invalid_research_step}
    end
  end
end
