defmodule Core.Technology.Catalog do
  @moduledoc """
  The technology dependency graph and the rules a valid graph must satisfy.

  This is an engine, not content. The default catalog is deliberately **empty**:
  no technology identity, discipline assignment or prerequisite chain has been
  approved, and shipping an illustrative graph here would make it content by
  accident. The illustrative graph from the design documents lives in this
  module's tests, where it proves the engine works without pretending to be
  the game's research tree.

  Override the complete list with `config :core, :technology_catalog, definitions`.

  ## What validation guarantees

  `validate/2` is the gate every catalog must pass before it is loaded. It
  rejects duplicate identifiers, references to technologies that do not exist,
  a technology listed twice in the same prerequisite group, self-dependencies,
  dependency cycles, unknown facilities, unknown disciplines, malformed skill
  requirements, prerequisite groups that can never be satisfied, and nodes that
  no sequence of research could ever reach.

  Reachability is only computed once the graph is structurally sound. A missing
  prerequisite or a cycle already makes large parts of a graph unreachable, and
  reporting both would bury the cause under its consequences.

  ## What validation does not do

  It does not check that unlock identifiers name real recipes, unless a caller
  supplies the known set with the `:recipes` option. Recipes do not exist yet.
  When they do, passing that set turns a typo in an unlock into a validation
  failure instead of a silent no-op, and this module needs no change for that.
  """

  alias Core.Skills.Catalog, as: Skills
  alias Core.Technology.{Definition, Facility}

  @default_technologies []

  @spec all() :: [Definition.t()]
  def all do
    Application.get_env(:core, :technology_catalog, @default_technologies)
  end

  @spec index([Definition.t()]) :: %{optional(String.t()) => Definition.t()}
  def index(definitions \\ all()) do
    Map.new(definitions, &{&1.id, &1})
  end

  @spec fetch(term(), [Definition.t()]) :: {:ok, Definition.t()} | :error
  def fetch(id, definitions \\ all())

  def fetch(id, definitions) when is_binary(id) do
    case Enum.find(definitions, &(&1.id == id)) do
      nil -> :error
      definition -> {:ok, definition}
    end
  end

  def fetch(_id, _definitions), do: :error

  @doc """
  Every technology identifier a requirement expression references, deduplicated.

  Used for dependency traversal and for showing a pilot what a branch depends
  on. Order follows first appearance so a rendered list is stable.
  """
  @spec requirement_ids(Definition.requirement()) :: [String.t()]
  def requirement_ids(requirement) do
    requirement |> collect_refs() |> Enum.uniq()
  end

  @doc "Every technology identifier this definition depends on."
  @spec prerequisite_ids(Definition.t()) :: [String.t()]
  def prerequisite_ids(%Definition{prerequisites: prerequisites}) do
    requirement_ids(prerequisites)
  end

  @doc """
  Whether a requirement expression is satisfied by a set of researched ids.

  `{:all_of, []}` is satisfied: a root technology has nothing to wait for.
  `{:any_of, []}` is never satisfied, which is why the catalog rejects it.
  A malformed expression is never satisfied, so a content error fails closed.
  """
  @spec satisfied?(Definition.requirement(), Enumerable.t()) :: boolean()
  def satisfied?(requirement, researched) do
    known = as_set(researched)
    evaluate(requirement, known)
  end

  @doc """
  Validate a catalog. Returns `:ok` or `{:error, problems}` with every distinct
  problem found, sorted for stable reporting.

  Options:

    * `:disciplines` - the discipline catalog to check against
    * `:facilities` - the facility identities to check against
    * `:recipes` - the known recipe identifiers; omit while recipes do not exist
  """
  @spec validate([Definition.t()], keyword()) :: :ok | {:error, [tuple()]}
  def validate(definitions, opts \\ [])

  def validate(definitions, opts) when is_list(definitions) do
    disciplines = Keyword.get(opts, :disciplines, Skills.all())
    facilities = Keyword.get(opts, :facilities, Facility.all())
    recipes = Keyword.get(opts, :recipes)

    with {:ok, shaped} <- all_definitions(definitions) do
      known = MapSet.new(shaped, & &1.id)

      problems =
        duplicate_ids(shaped) ++
          Enum.flat_map(shaped, fn definition ->
            definition_problems(definition, disciplines, facilities, recipes, known)
          end)

      references_sound? = not Enum.any?(problems, &reference_problem?/1)
      cycles = if references_sound?, do: cycles(shaped), else: []

      problems =
        cond do
          cycles != [] -> problems ++ cycles
          references_sound? -> problems ++ unreachable(shaped)
          true -> problems
        end

      case problems |> Enum.uniq() |> Enum.sort() do
        [] -> :ok
        found -> {:error, found}
      end
    end
  end

  def validate(_definitions, _opts), do: {:error, [{:not_a_catalog, :expected_a_list}]}

  defp all_definitions(definitions) do
    case Enum.reject(definitions, &match?(%Definition{}, &1)) do
      [] -> {:ok, definitions}
      foreign -> {:error, Enum.map(foreign, &{:not_a_definition, inspect(&1)})}
    end
  end

  defp duplicate_ids(definitions) do
    definitions
    |> Enum.frequencies_by(& &1.id)
    |> Enum.filter(fn {_id, count} -> count > 1 end)
    |> Enum.map(fn {id, _count} -> {:duplicate_id, id} end)
  end

  defp definition_problems(definition, disciplines, facilities, recipes, known) do
    %Definition{id: id} = definition

    identity_problems(id) ++
      discipline_problems(definition, disciplines) ++
      facility_problems(definition, facilities) ++
      skill_problems(definition, disciplines) ++
      unlock_problems(definition, recipes) ++
      evidence_problems(definition) ++
      requirement_problems(id, definition.prerequisites) ++
      missing_problems(definition, known) ++
      self_dependency(definition)
  end

  defp identity_problems(id) when is_binary(id) do
    if String.trim(id) == "", do: [{:blank_id, id}], else: []
  end

  defp identity_problems(id), do: [{:invalid_id, inspect(id)}]

  defp discipline_problems(%Definition{id: id, discipline: discipline}, disciplines) do
    if Skills.discipline?(discipline, disciplines),
      do: [],
      else: [{:invalid_discipline, id, discipline}]
  end

  defp facility_problems(%Definition{id: id, required_facility: facility}, facilities) do
    if Facility.facility?(facility, facilities),
      do: [],
      else: [{:invalid_facility, id, facility}]
  end

  defp skill_problems(%Definition{id: id, required_skills: skills}, disciplines)
       when is_map(skills) do
    Enum.flat_map(skills, fn
      {discipline, level} ->
        cond do
          not Skills.discipline?(discipline, disciplines) ->
            [{:invalid_skill, id, discipline}]

          not Skills.level?(discipline, level, disciplines) ->
            [{:invalid_skill_level, id, discipline, level}]

          true ->
            []
        end
    end)
  end

  defp skill_problems(%Definition{id: id}, _disciplines), do: [{:invalid_skill_requirements, id}]

  defp unlock_problems(%Definition{id: id, unlocks: unlocks}, recipes) when is_list(unlocks) do
    shape =
      unlocks
      |> Enum.reject(&(is_binary(&1) and String.trim(&1) != ""))
      |> Enum.map(&{:invalid_unlock, id, inspect(&1)})

    duplicates =
      unlocks
      |> Enum.filter(&is_binary/1)
      |> Enum.frequencies()
      |> Enum.filter(fn {_unlock, count} -> count > 1 end)
      |> Enum.map(fn {unlock, _count} -> {:duplicate_unlock, id, unlock} end)

    unknown =
      if is_nil(recipes) do
        []
      else
        permitted = as_set(recipes)

        unlocks
        |> Enum.filter(&is_binary/1)
        |> Enum.reject(&MapSet.member?(permitted, &1))
        |> Enum.map(&{:unknown_unlock, id, &1})
      end

    shape ++ duplicates ++ unknown
  end

  defp unlock_problems(%Definition{id: id}, _recipes), do: [{:invalid_unlocks, id}]

  defp evidence_problems(%Definition{id: id, evidence: evidence}) when is_list(evidence) do
    evidence
    |> Enum.reject(&(is_binary(&1) and String.trim(&1) != ""))
    |> Enum.map(&{:invalid_evidence, id, inspect(&1)})
  end

  defp evidence_problems(%Definition{id: id}), do: [{:invalid_evidence_list, id}]

  defp self_dependency(%Definition{id: id} = definition) do
    if id in prerequisite_ids(definition), do: [{:self_dependency, id}], else: []
  end

  defp missing_problems(%Definition{id: id} = definition, known) do
    definition
    |> prerequisite_ids()
    |> Enum.reject(&MapSet.member?(known, &1))
    |> Enum.map(&{:missing_prerequisite, id, &1})
  end

  # Walks the expression, reporting malformed nodes, unsatisfiable groups and a
  # technology named twice in the same group. The same id in two different
  # branches is legitimate: that is a shared prerequisite, not a duplicate edge.
  defp requirement_problems(id, requirement) do
    case requirement do
      value when is_binary(value) ->
        []

      {group, members} when group in [:all_of, :any_of] and is_list(members) ->
        empty =
          if group == :any_of and members == [],
            do: [{:unsatisfiable_group, id}],
            else: []

        duplicates =
          members
          |> Enum.filter(&is_binary/1)
          |> Enum.frequencies()
          |> Enum.filter(fn {_member, count} -> count > 1 end)
          |> Enum.map(fn {member, _count} -> {:duplicate_edge, id, member} end)

        empty ++ duplicates ++ Enum.flat_map(members, &requirement_problems(id, &1))

      other ->
        [{:malformed_requirement, id, inspect(other)}]
    end
  end

  defp reference_problem?({:missing_prerequisite, _id, _missing}), do: true
  defp reference_problem?({:self_dependency, _id}), do: true
  defp reference_problem?({:malformed_requirement, _id, _term}), do: true
  defp reference_problem?({:duplicate_id, _id}), do: true
  defp reference_problem?(_problem), do: false

  # Iterative three-colour depth-first search. A cycle is reported once, under
  # the rotation that starts at its smallest identifier, so the same cycle
  # always reports identically whatever order the catalog was written in.
  defp cycles(definitions) do
    graph = Map.new(definitions, &{&1.id, prerequisite_ids(&1)})

    {_visited, found} =
      Enum.reduce(definitions, {MapSet.new(), []}, fn %Definition{id: id}, {visited, found} ->
        if MapSet.member?(visited, id) do
          {visited, found}
        else
          walk(id, graph, visited, [], found)
        end
      end)

    found
    |> Enum.map(&normalize_cycle/1)
    |> Enum.uniq()
    |> Enum.map(&{:circular_dependency, &1})
  end

  defp walk(id, graph, visited, stack, found) do
    cond do
      id in stack ->
        cycle = stack |> Enum.reverse() |> Enum.drop_while(&(&1 != id))
        {visited, [cycle | found]}

      MapSet.member?(visited, id) ->
        {visited, found}

      true ->
        {inner_visited, inner_found} =
          graph
          |> Map.get(id, [])
          |> Enum.reduce({visited, found}, fn next, {seen, acc} ->
            walk(next, graph, seen, [id | stack], acc)
          end)

        {MapSet.put(inner_visited, id), inner_found}
    end
  end

  defp normalize_cycle(cycle) do
    smallest = Enum.min(cycle)
    {before, from} = Enum.split_while(cycle, &(&1 != smallest))
    from ++ before
  end

  # A node is reachable when its prerequisite expression can be satisfied by
  # some sequence of research starting from roots. Memoized, and a node already
  # being computed counts as unreachable so the walk terminates.
  defp unreachable(definitions) do
    graph = Map.new(definitions, &{&1.id, &1.prerequisites})

    {_cache, problems} =
      Enum.reduce(definitions, {%{}, []}, fn %Definition{id: id}, {cache, problems} ->
        {cache, reachable?} = reachable(id, graph, cache, MapSet.new())
        {cache, if(reachable?, do: problems, else: [{:unreachable, id} | problems])}
      end)

    problems
  end

  defp reachable(id, graph, cache, visiting) do
    cond do
      Map.has_key?(cache, id) ->
        {cache, Map.fetch!(cache, id)}

      MapSet.member?(visiting, id) ->
        {cache, false}

      not Map.has_key?(graph, id) ->
        {cache, false}

      true ->
        {cache, result} =
          resolve(Map.fetch!(graph, id), graph, cache, MapSet.put(visiting, id))

        {Map.put(cache, id, result), result}
    end
  end

  defp resolve(requirement, graph, cache, visiting) do
    case requirement do
      value when is_binary(value) ->
        reachable(value, graph, cache, visiting)

      {:all_of, members} when is_list(members) ->
        Enum.reduce(members, {cache, true}, fn member, {seen, acc} ->
          {next, result} = resolve(member, graph, seen, visiting)
          {next, acc and result}
        end)

      {:any_of, members} when is_list(members) ->
        Enum.reduce(members, {cache, false}, fn member, {seen, acc} ->
          {next, result} = resolve(member, graph, seen, visiting)
          {next, acc or result}
        end)

      _malformed ->
        {cache, false}
    end
  end

  defp evaluate(requirement, known) do
    case requirement do
      value when is_binary(value) -> MapSet.member?(known, value)
      {:all_of, members} when is_list(members) -> Enum.all?(members, &evaluate(&1, known))
      {:any_of, members} when is_list(members) -> Enum.any?(members, &evaluate(&1, known))
      _malformed -> false
    end
  end

  defp collect_refs(requirement) do
    case requirement do
      value when is_binary(value) -> [value]
      {group, members} when group in [:all_of, :any_of] and is_list(members) ->
        Enum.flat_map(members, &collect_refs/1)

      _malformed ->
        []
    end
  end

  defp as_set(%MapSet{} = set), do: set
  defp as_set(enumerable), do: MapSet.new(enumerable)
end
