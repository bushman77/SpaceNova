defmodule Core.Capability do
  @moduledoc """
  Whether a pilot may own, equip, operate, benefit from, repair, manufacture or
  trade a thing — each decided independently.

  This is section 5 of the game direction expressed as code, and it is the rule
  that makes personal competency and researched technology matter. Without it,
  skills and a technology graph are records nobody consults.

  ## The separation

  Seven capabilities, resolved separately:

  | Capability | What it actually takes |
  |---|---|
  | `:own` | A valid acquisition. Nothing else. |
  | `:equip` | A slot it fits, and owning one. |
  | `:operate` | Genuine operating competency, where any is justified. |
  | `:benefit` | Having a working one equipped. |
  | `:repair` | Researched knowledge, competency, tools and materials. |
  | `:manufacture` | Researched technology, competency, a facility and materials. |
  | `:trade` | Owning it, and permission to transfer it. |

  The consequence the direction cares about: a pilot who is given an advanced
  environmental suit is protected by it immediately, and still cannot repair it
  or build another until they have done the research themselves. Ownership
  transfers. Understanding does not.

  ## What this module refuses to express

  There is no way to require research in order to own or to benefit from
  something, because section 5 forbids gating basic ownership and use that way
  and `Requirements` provides no field for it. If a future design wants that, it
  has to change the data model deliberately rather than pass a flag.

  There is no character level anywhere. Every refusal names a specific missing
  technology, competency, facility, tool or material, which is also what makes
  a refusal explainable to the player rather than merely final.

  ## Manufacturing does not require owning one

  Deliberately. Being able to build a thing is what the research was for, and
  requiring an example to copy would make the first of anything impossible.
  """

  alias Core.Capability.{Holder, Requirements, Step}
  alias Core.Skills.Catalog, as: Skills

  @actions [:own, :equip, :operate, :benefit, :repair, :manufacture, :trade]

  @type action :: :own | :equip | :operate | :benefit | :repair | :manufacture | :trade
  @type assessment :: %{allowed?: boolean(), missing: [tuple()]}

  @doc "The capabilities this module resolves."
  @spec actions() :: [action()]
  def actions, do: @actions

  @doc """
  Whether a pilot may take an action on a thing.

  Use `assess/4` when the answer needs explaining; this is for the places that
  only need to permit or refuse.
  """
  @spec can?(action(), Requirements.t(), Holder.t(), keyword()) :: boolean()
  def can?(action, %Requirements{} = requirements, %Holder{} = holder, opts \\ []) do
    assess(action, requirements, holder, opts).allowed?
  end

  @doc """
  Assess one capability, reporting every reason it is refused.

  `missing` is empty exactly when `allowed?` is true. Each entry names a
  specific thing that is absent, so an interface can tell a pilot what to go and
  get instead of showing them a locked control.
  """
  @spec assess(action(), Requirements.t(), Holder.t(), keyword()) :: assessment()
  def assess(action, requirements, holder, opts \\ [])

  def assess(action, %Requirements{} = requirements, %Holder{} = holder, opts)
      when action in @actions do
    holder = Holder.normalize(holder)
    missing = reasons(action, requirements, holder, opts)
    %{allowed?: missing == [], missing: missing}
  end

  def assess(action, %Requirements{}, %Holder{}, _opts) do
    %{allowed?: false, missing: [{:unknown_capability, action}]}
  end

  @doc """
  Assess every capability at once, as `%{action => assessment}`.

  This is the section 5 table for one thing and one pilot, which is what an
  item inspection panel wants: wearable yes, repairable not yet, and the reason.
  """
  @spec assess_all(Requirements.t(), Holder.t(), keyword()) :: %{action() => assessment()}
  def assess_all(%Requirements{} = requirements, %Holder{} = holder, opts \\ []) do
    Map.new(@actions, &{&1, assess(&1, requirements, holder, opts)})
  end

  # --- Ownership and use: never gated on knowledge -------------------------

  defp reasons(:own, %Requirements{id: id}, holder, _opts) do
    if Holder.owns?(holder, id), do: [], else: [{:not_owned, id}]
  end

  defp reasons(:equip, %Requirements{id: id, slot: slot}, holder, _opts) do
    ownership = if Holder.owns?(holder, id), do: [], else: [{:not_owned, id}]

    cond do
      is_nil(slot) ->
        ownership ++ [{:not_equippable, id}]

      true ->
        case Map.get(holder.equipped, slot) do
          nil -> ownership
          ^id -> ownership
          other -> ownership ++ [{:slot_occupied, slot, other}]
        end
    end
  end

  defp reasons(:operate, %Requirements{} = requirements, holder, opts) do
    # Empty for anything a person could reasonably work out. Section 5 permits
    # operating competency only where genuinely justified, and populating this
    # everywhere would recreate the character level it forbids.
    skill_reasons(requirements.operating_skills, holder, opts)
  end

  defp reasons(:benefit, %Requirements{id: id, slot: slot} = requirements, holder, opts) do
    threshold = Keyword.get(opts, :serviceable_above, 0.0)

    cond do
      is_nil(slot) ->
        [{:not_equippable, id}]

      Map.get(holder.equipped, slot) != id ->
        [{:not_equipped, id}]

      true ->
        # A worn thing that is wrecked protects nobody. Whether partial
        # condition degrades the benefit smoothly is a balance question this
        # does not answer.
        unserviceable(requirements, holder, threshold)
    end
  end

  # --- Making and mending: gated on knowledge, competency and the world ----

  defp reasons(:manufacture, %Requirements{id: id, manufacture: step}, holder, opts) do
    case step do
      %Step{} -> step_reasons(step, holder, opts)
      _absent -> [{:not_manufacturable, id}]
    end
  end

  defp reasons(:repair, %Requirements{id: id, repair: step}, holder, opts) do
    case step do
      %Step{} ->
        damaged =
          holder
          |> Holder.instances_of(id)
          |> Enum.any?(fn instance -> Map.get(holder.condition, instance, 1.0) < 1.0 end)

        subject = if damaged, do: [], else: [{:nothing_to_repair, id}]
        subject ++ step_reasons(step, holder, opts)

      _absent ->
        [{:not_repairable, id}]
    end
  end

  defp reasons(:trade, %Requirements{id: id, tradeable: tradeable}, holder, _opts) do
    ownership = if Holder.owns?(holder, id), do: [], else: [{:not_owned, id}]
    bound = if tradeable, do: [], else: [{:not_tradeable, id}]

    permission =
      if holder.transfer_permission, do: [], else: [{:no_transfer_permission, id}]

    ownership ++ bound ++ permission
  end

  # --- Shared requirement checks -------------------------------------------

  defp step_reasons(%Step{} = step, holder, opts) do
    technology_reasons(step.technologies, holder) ++
      skill_reasons(step.skills, holder, opts) ++
      facility_reasons(step.facility, holder) ++
      tool_reasons(step.tools, holder) ++
      material_reasons(step.materials, holder)
  end

  defp technology_reasons(technologies, holder) do
    technologies
    |> Enum.reject(&MapSet.member?(holder.technologies, &1))
    |> Enum.map(&{:technology, &1})
  end

  defp skill_reasons(skills, holder, opts) do
    disciplines = Keyword.get(opts, :disciplines, Skills.all())

    Enum.flat_map(skills, fn {discipline, required} ->
      held = Map.get(holder.skills, discipline, 0)

      cond do
        not Skills.discipline?(discipline, disciplines) ->
          # An unrecognized discipline can never be satisfied. Failing closed
          # keeps a typo in a recipe from quietly removing a requirement.
          [{:unknown_discipline, discipline}]

        not (is_integer(held) and is_integer(required)) ->
          [{:skill, discipline, required, held}]

        held < required ->
          [{:skill, discipline, required, held}]

        true ->
          []
      end
    end)
  end

  defp facility_reasons(nil, _holder), do: []

  defp facility_reasons(facility, holder) do
    if MapSet.member?(holder.facilities, facility), do: [], else: [{:facility, facility}]
  end

  defp tool_reasons(tools, holder) do
    tools
    |> Enum.reject(&Holder.owns?(holder, &1))
    |> Enum.map(&{:tool, &1})
  end

  defp material_reasons(materials, holder) do
    Enum.flat_map(materials, fn {item, required} ->
      held = Map.get(holder.materials, item, 0)
      if held >= required, do: [], else: [{:material, item, required, held}]
    end)
  end

  defp unserviceable(%Requirements{id: id}, holder, threshold) do
    worn = Holder.instances_of(holder, id)

    serviceable? =
      Enum.any?(worn, fn instance -> Map.get(holder.condition, instance, 1.0) > threshold end)

    cond do
      worn == [] -> [{:not_owned, id}]
      serviceable? -> []
      true -> [{:unserviceable, id}]
    end
  end
end
