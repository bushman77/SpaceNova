defmodule SpaceNova.Progression do
  @moduledoc """
  Authenticated, read-only pilot progression projection.

  The technology catalog is not sent to the client. Only visible definitions
  and visible prerequisite identities are projected. Practice is independent
  of competency and knowledge; this view never starts or finishes research.
  """

  alias Core.Skills.Catalog, as: SkillCatalog
  alias Core.Technology.{Catalog, Knowledge, Visibility}
  alias SpaceNova.{Research, Skills}

  def snapshot(user_id) when is_integer(user_id) and user_id > 0 do
    project(Catalog.all(), Research.knowledge(user_id), Skills.practice_counts(user_id))
  end

  def snapshot(_), do: {:error, :invalid_pilot}

  def snapshot(user_id, facts, entries) when is_integer(user_id) and user_id > 0 do
    alias SpaceNova.World.{SurfaceEquipment, SurfaceResearch}
    knowledge = Research.knowledge(user_id)
    {knowledge, opts} =
      case SurfaceResearch.anchor(facts, SurfaceResearch.bench(entries)) do
        {:ok, _, _} -> {%{knowledge | facilities: MapSet.new([:research_bench])}, [research_site: {"sol", "earth"}]}
        _ -> {knowledge, []}
      end
    with {:ok, view} <- project(Catalog.all(), knowledge, Skills.practice_counts(user_id), opts) do
      work = SurfaceResearch.status(user_id, facts, entries)
      nodes = Enum.map(view.technologies, fn node ->
        Map.put(node, :starter_work, Map.get(work, node.id))
      end)
      {:ok, %{view | technologies: nodes} |> Map.put(:blueprints, SurfaceEquipment.construction_blueprints(user_id))}
    end
  end

  @doc "Pure projection for the authored graph and already verified player state."
  def project(definitions, %Knowledge{} = knowledge, practice_counts, opts \\ []) do
    with :ok <- Catalog.validate(definitions) do
      knowledge = Knowledge.normalize(knowledge)
      visible = Visibility.visible(definitions, knowledge, opts)
      by_id = Map.new(visible, fn {definition, _state} -> {definition.id, definition} end)

      technologies =
        Enum.map(visible, fn {definition, state} ->
          acquired? = state in [:researched, :manufacturable]
          %{
            id: definition.id,
            name: title(definition.id),
            discipline: Atom.to_string(definition.discipline),
            system: definition.system,
            site: site_label(definition.research_site),
            state: Atom.to_string(state),
            retired: definition.retired,
            dependencies: Enum.filter(Catalog.prerequisite_ids(definition), &Map.has_key?(by_id, &1)),
            prerequisites: requirement(definition.prerequisites, by_id, knowledge.researched),
            blockers: if(acquired?, do: [], else: blockers(definition, knowledge, opts)),
            unlocks: Enum.map(definition.unlocks, &humanize/1)
          }
        end)

      skills =
        Enum.map(SkillCatalog.all(), fn discipline ->
          %{
            id: Atom.to_string(discipline.id),
            name: discipline.name,
            summary: discipline.summary,
            competency: Map.get(knowledge.skills, discipline.id, 0),
            practice_events: Map.get(practice_counts, discipline.id, 0)
          }
        end)

      {:ok, %{available: true, technologies: technologies, skills: skills}}
    else
      _ -> {:error, :invalid_progression_catalog}
    end
  end

  # Never disclose an undiscovered prerequisite identity, even indirectly
  # through the expression or a blocker for a visible technology.
  defp requirement(id, visible, researched) when is_binary(id) do
    if Map.has_key?(visible, id) do
      %{kind: "technology", id: id, label: title(id), satisfied: MapSet.member?(researched, id)}
    else
      %{kind: "undiscovered", label: "Undiscovered prerequisite", satisfied: false}
    end
  end

  defp requirement({mode, children} = expression, visible, researched)
       when mode in [:all_of, :any_of] do
    %{
      kind: "group",
      mode: if(mode == :all_of, do: "all", else: "any"),
      satisfied: Catalog.satisfied?(expression, researched),
      children: Enum.map(children, &requirement(&1, visible, researched))
    }
  end

  defp blockers(definition, knowledge, opts) do
    definition
    |> Visibility.blockers(knowledge, opts)
    |> Enum.flat_map(fn
      {:prerequisite, _id} -> [] # The redacted expression already explains AND/OR.
      {:evidence, id} -> [%{kind: "evidence", label: humanize(id)}]
      {:facility, id} -> [%{kind: "facility", label: humanize(id)}]
      {:skill, id, required, held} ->
        [%{kind: "skill", label: humanize(id), required: required, held: held}]
      {:research_site, site} -> [%{kind: "research_site", label: site_label(site)}]
      {:retired, _id} -> [%{kind: "retired", label: "Research retired"}]
      _ -> []
    end)
  end

  defp title("construction.basic_masonry"), do: "Basic masonry"
  defp title("engineering.foundation"), do: "Foundation engineering"
  defp title("energy.storage"), do: "Energy storage"
  defp title("electronics.precision"), do: "Precision electronics"
  defp title(id), do: humanize(id)

  defp humanize(value) do
    value
    |> to_string()
    |> String.split(".")
    |> List.last()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp site_label(nil), do: nil
  defp site_label({system, nil}), do: humanize(system)
  defp site_label({system, body}), do: humanize(system) <> " / " <> humanize(body)
end
