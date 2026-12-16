defmodule Core.Technology.Visibility do
  @moduledoc """
  What a pilot may see of the technology graph, and where each node stands.

  The six states of section 20 are kept genuinely distinct, because collapsing
  any two of them loses something the design depends on:

    * `:undiscovered` - the pilot has no reason to believe this exists. Never
      sent to a client.
    * `:opportunity` - known to exist, prerequisites not yet met. This is the
      goal a pilot can work toward.
    * `:eligible` - every prerequisite, evidence, facility and skill
      requirement is satisfied, and research has not started.
    * `:in_progress` - under research now.
    * `:researched` - the knowledge is held. It stays held even if the catalog
      later retires the technology.
    * `:manufacturable` - researched, and the industrial system reports the
      pilot can actually build what it unlocks.

  A technology can be researched while its manufacturing requirements remain
  unavailable, which is why the last two states are separate. Knowing how a
  reactor works is not the same as having a laboratory, a supply chain and the
  materials to build one.

  ## Spoiler containment

  `visible/3` is the only function a transport layer should use to decide what
  to send. It drops every `:undiscovered` node, so an unexplored system's
  research branches and any campaign content gated behind them cannot be read
  off a client payload. Filtering in the client would publish the whole graph
  to anyone willing to open a console.
  """

  alias Core.Skills.Catalog, as: Skills
  alias Core.Technology.{Catalog, Definition, Knowledge, Site}

  @type state ::
          :undiscovered | :opportunity | :eligible | :in_progress | :researched | :manufacturable

  @doc """
  The state of one technology for one pilot.

  A retired technology the pilot already researched still reads as researched.
  A retired technology they never researched reads as undiscovered: a tombstone
  exists so stored knowledge resolves, not so it can be worked toward.
  """
  @spec state(Definition.t(), Knowledge.t(), keyword()) :: state()
  def state(%Definition{} = definition, %Knowledge{} = knowledge, opts \\ []) do
    knowledge = Knowledge.normalize(knowledge)

    cond do
      MapSet.member?(knowledge.researched, definition.id) ->
        if manufacturable?(definition, knowledge), do: :manufacturable, else: :researched

      definition.retired ->
        :undiscovered

      MapSet.member?(knowledge.in_progress, definition.id) ->
        :in_progress

      not discovered?(definition, knowledge) ->
        :undiscovered

      eligible?(definition, knowledge, opts) ->
        :eligible

      true ->
        :opportunity
    end
  end

  @doc """
  Whether the pilot has any reason to know this technology exists.

  A technology that is not hidden is always discoverable: it is ordinary,
  documented engineering. A hidden one needs evidence - an analyzed sample, a
  recovered schematic, a validated prototype, something found in the world.
  Holding any one piece of its evidence is enough to reveal that the line of
  research exists; satisfying all of it is a separate question, answered by
  `eligible?/3`.
  """
  @spec discovered?(Definition.t(), Knowledge.t()) :: boolean()
  def discovered?(%Definition{hidden: false}, %Knowledge{}), do: true

  def discovered?(%Definition{evidence: evidence}, %Knowledge{} = knowledge) do
    held = Knowledge.normalize(knowledge).evidence
    Enum.any?(evidence, &MapSet.member?(held, &1))
  end

  @doc """
  Whether every requirement for beginning this research is satisfied.

  Prerequisites, evidence, facility and skills are all checked. Eligibility
  says nothing about whether the pilot has started, and nothing about whether
  the research would succeed.
  """
  @spec eligible?(Definition.t(), Knowledge.t(), keyword()) :: boolean()
  def eligible?(%Definition{} = definition, %Knowledge{} = knowledge, opts \\ []) do
    knowledge = Knowledge.normalize(knowledge)
    disciplines = Keyword.get(opts, :disciplines, Skills.all())

    not definition.retired and
      Catalog.satisfied?(definition.prerequisites, knowledge.researched) and
      Enum.all?(definition.evidence, &MapSet.member?(knowledge.evidence, &1)) and
      facility_available?(definition, knowledge) and
      Site.matches?(definition, Keyword.get(opts, :research_site)) and
      skills_met?(definition, knowledge, disciplines)
  end

  @doc """
  Every reason this technology is not yet eligible, for a pilot who can already
  see it. Returns `[]` when it is eligible.

  This exists so the interface can tell a pilot what is actually missing
  instead of showing a locked node with no explanation. It is only meaningful
  for a discovered technology, and callers must not render it for one that is
  `:undiscovered`.
  """
  @spec blockers(Definition.t(), Knowledge.t(), keyword()) :: [tuple()]
  def blockers(%Definition{} = definition, %Knowledge{} = knowledge, opts \\ []) do
    knowledge = Knowledge.normalize(knowledge)
    disciplines = Keyword.get(opts, :disciplines, Skills.all())

    retired = if definition.retired, do: [{:retired, definition.id}], else: []

    prerequisites =
      if Catalog.satisfied?(definition.prerequisites, knowledge.researched) do
        []
      else
        definition
        |> Catalog.prerequisite_ids()
        |> Enum.reject(&MapSet.member?(knowledge.researched, &1))
        |> Enum.map(&{:prerequisite, &1})
      end

    evidence =
      definition.evidence
      |> Enum.reject(&MapSet.member?(knowledge.evidence, &1))
      |> Enum.map(&{:evidence, &1})

    facility =
      if facility_available?(definition, knowledge),
        do: [],
        else: [{:facility, definition.required_facility}]

    skills =
      definition.required_skills
      |> Enum.reject(fn {discipline, level} ->
        meets_skill?(knowledge, disciplines, discipline, level)
      end)
      |> Enum.map(fn {discipline, level} ->
        {:skill, discipline, level, Map.get(knowledge.skills, discipline, 0)}
      end)

    site =
      if Site.matches?(definition, Keyword.get(opts, :research_site)),
        do: [],
        else: [{:research_site, definition.research_site}]

    retired ++ prerequisites ++ evidence ++ facility ++ skills ++ site
  end

  @doc """
  The catalog as this pilot may see it: `{definition, state}` pairs with every
  undiscovered technology removed.

  This is the server-side filter. Call it before building any payload.
  """
  @spec visible([Definition.t()], Knowledge.t(), keyword()) :: [{Definition.t(), state()}]
  def visible(definitions, %Knowledge{} = knowledge, opts \\ []) do
    knowledge = Knowledge.normalize(knowledge)

    definitions
    |> Enum.map(&{&1, state(&1, knowledge, opts)})
    |> Enum.reject(fn {_definition, state} -> state == :undiscovered end)
  end

  @doc "Technologies the pilot could begin researching right now."
  @spec eligible([Definition.t()], Knowledge.t(), keyword()) :: [Definition.t()]
  def eligible(definitions, %Knowledge{} = knowledge, opts \\ []) do
    knowledge = Knowledge.normalize(knowledge)

    definitions
    |> Enum.filter(&(state(&1, knowledge, opts) == :eligible))
  end

  defp manufacturable?(%Definition{unlocks: []}, %Knowledge{}), do: false

  defp manufacturable?(%Definition{unlocks: unlocks}, %Knowledge{manufacturing: available}) do
    Enum.all?(unlocks, &MapSet.member?(available, &1))
  end

  defp facility_available?(%Definition{required_facility: nil}, %Knowledge{}), do: true

  defp facility_available?(%Definition{required_facility: facility}, %Knowledge{} = knowledge) do
    MapSet.member?(knowledge.facilities, facility)
  end

  defp skills_met?(%Definition{required_skills: skills}, knowledge, disciplines) do
    Enum.all?(skills, fn {discipline, level} ->
      meets_skill?(knowledge, disciplines, discipline, level)
    end)
  end

  defp meets_skill?(knowledge, disciplines, discipline, level) do
    held = Map.get(knowledge.skills, discipline, 0)

    Skills.discipline?(discipline, disciplines) and is_integer(held) and is_integer(level) and
      held >= level
  end
end
