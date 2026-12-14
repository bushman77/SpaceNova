defmodule Core.Skills.Catalog do
  @moduledoc """
  The disciplines in which a pilot can become personally competent.

  This catalog is deliberately only a catalog. It names the fields, bounds
  them, and provides a bounded shape for deriving a benefit from a level. It
  does not award competency, does not define advancement curves, and does not
  assign per-discipline benefit values: those require separate balancing.

  What it does enforce is the direction's central rule. Competency is personal
  and per-discipline. It is never pooled, never spent as a currency, and never
  converted between fields. Nothing here returns a single number describing how
  advanced a pilot is overall, because no such number exists.

  Override the complete list with `config :core, :skill_catalog, disciplines`.
  """

  alias Core.Skills.Discipline

  @default_disciplines [
    %Discipline{
      id: :mining,
      name: "Mining",
      summary: "Locating deposits and extracting ore without wasting the seam."
    },
    %Discipline{
      id: :construction,
      name: "Construction",
      summary: "Surveying ground and assembling structures that hold."
    },
    %Discipline{
      id: :mechanical_engineering,
      name: "Mechanical engineering",
      summary: "Building, maintaining and repairing moving machinery."
    },
    %Discipline{
      id: :metallurgy,
      name: "Metallurgy",
      summary: "Refining ore and working metals into usable alloys."
    },
    %Discipline{
      id: :chemistry,
      name: "Chemistry",
      summary: "Producing compounds, polymers, propellants and reagents."
    },
    %Discipline{
      id: :electronics,
      name: "Electronics",
      summary: "Fabricating and diagnosing circuits, sensors and controllers."
    },
    %Discipline{
      id: :piloting,
      name: "Piloting",
      summary: "Handling a craft precisely under load, damage and pressure."
    },
    %Discipline{
      id: :navigation,
      name: "Navigation",
      summary: "Plotting accurate courses and reading unfamiliar space."
    },
    %Discipline{
      id: :aerospace_engineering,
      name: "Aerospace engineering",
      summary: "Designing and assembling airframes, hulls and propulsion."
    },
    %Discipline{
      id: :energy_systems,
      name: "Energy systems",
      summary: "Generating, storing and distributing power safely."
    },
    %Discipline{
      id: :environmental_science,
      name: "Environmental science",
      summary: "Reading hostile environments and engineering against them."
    },
    %Discipline{
      id: :medicine,
      name: "Medicine",
      summary: "Treating injury and sustaining crews away from support."
    },
    %Discipline{
      id: :biotechnology,
      name: "Biotechnology",
      summary: "Culturing, characterizing and applying living systems."
    },
    %Discipline{
      id: :xenoscience,
      name: "Xenoscience",
      summary: "Studying phenomena and organisms with no terrestrial analogue."
    },
    %Discipline{
      id: :combat,
      name: "Combat",
      summary: "Fighting effectively and surviving a fight already started."
    }
  ]

  @spec all() :: [Discipline.t()]
  def all do
    Application.get_env(:core, :skill_catalog, @default_disciplines)
  end

  @spec ids() :: [atom()]
  def ids, do: Enum.map(all(), & &1.id)

  @spec fetch(atom(), [Discipline.t()]) :: {:ok, Discipline.t()} | :error
  def fetch(id, catalog \\ all())

  def fetch(id, catalog) when is_atom(id) and not is_nil(id) do
    case Enum.find(catalog, &(&1.id == id)) do
      nil -> :error
      discipline -> {:ok, discipline}
    end
  end

  def fetch(_id, _catalog), do: :error

  @doc "Whether `id` names a discipline in the catalog."
  @spec discipline?(term(), [Discipline.t()]) :: boolean()
  def discipline?(id, catalog \\ all()) do
    match?({:ok, _}, fetch(id, catalog))
  end

  @doc """
  The structural ceiling for a discipline, or `:error` for an unknown one.

  Callers must treat this as the bound on every derived benefit, so that no
  competency can produce an unbounded effect.
  """
  @spec max_level(atom(), [Discipline.t()]) :: {:ok, pos_integer()} | :error
  def max_level(id, catalog \\ all()) do
    with {:ok, discipline} <- fetch(id, catalog), do: {:ok, discipline.max_level}
  end

  @doc """
  Whether `level` is a legal competency for `id`.

  Levels are whole numbers from zero to the discipline's ceiling. Zero is a
  real value: it means untrained, not absent.
  """
  @spec level?(atom(), term(), [Discipline.t()]) :: boolean()
  def level?(id, level, catalog \\ all())

  def level?(id, level, catalog) when is_integer(level) and level >= 0 do
    case max_level(id, catalog) do
      {:ok, ceiling} -> level <= ceiling
      :error -> false
    end
  end

  def level?(_id, _level, _catalog), do: false

  @doc """
  Clamp `level` into the discipline's legal range.

  Used when applying an authoritative change, so that a bad input is corrected
  rather than stored. An unknown discipline clamps to zero, never to a default
  ceiling: an unrecognized field must not confer competency.
  """
  @spec clamp_level(atom(), term(), [Discipline.t()]) :: non_neg_integer()
  def clamp_level(id, level, catalog \\ all())

  def clamp_level(id, level, catalog) when is_integer(level) do
    case max_level(id, catalog) do
      {:ok, ceiling} -> level |> max(0) |> min(ceiling)
      :error -> 0
    end
  end

  def clamp_level(_id, _level, _catalog), do: 0

  @doc """
  A bounded benefit for a competency: nothing at level zero, rising linearly to
  `at_max` at the discipline's ceiling, clamped at both ends.

  This is a bounded and understandable *shape*, not an approved balance curve.
  Every `at_max` is supplied by its caller and remains subject to review. The
  guarantee this function makes is narrower and more important: whatever a
  caller asks for, the result lies between zero and `at_max` inclusive, so no
  competency can produce an unbounded effect.

  `at_max` must not be negative. A competency is a benefit; a penalty for being
  unskilled belongs in the rule that reads the level, not in this shape.
  """
  @spec bounded_bonus(atom(), term(), number(), [Discipline.t()]) :: float()
  def bounded_bonus(id, level, at_max, catalog \\ all())

  def bounded_bonus(id, level, at_max, catalog) when is_number(at_max) and at_max >= 0 do
    case max_level(id, catalog) do
      {:ok, ceiling} when ceiling > 0 ->
        at_max * (clamp_level(id, level, catalog) / ceiling)

      _unknown_or_degenerate ->
        0.0
    end
  end

  def bounded_bonus(_id, _level, _at_max, _catalog), do: 0.0
end
