defmodule Core.Technology.Knowledge do
  @moduledoc """
  What one pilot currently knows, holds and can reach.

  This is a read model assembled by the server from persisted state. It is
  never accepted from a client: a client that could describe its own knowledge
  could describe itself into any technology in the graph.

  * `researched` - technology ids the pilot has acquired
  * `in_progress` - technology ids currently under research
  * `evidence` - discovery evidence ids the pilot holds, from samples,
    schematics, validated prototypes, quest findings and exploration
  * `skills` - competency level per discipline
  * `facilities` - facility kinds the pilot can currently use: owned, placed,
    powered and in condition. Presence here is a claim about the world, not
    about the pilot's knowledge.
  * `manufacturing` - unlock ids the industrial system reports the pilot can
    actually act on now. The production system that populates this does not
    exist yet, so it is empty in practice and nothing reports as
    manufacturable. That is deliberate: researching a technology must not
    imply the ability to build with it.
  """

  defstruct researched: nil,
            in_progress: nil,
            evidence: nil,
            skills: %{},
            facilities: nil,
            manufacturing: nil

  @type t :: %__MODULE__{
          researched: MapSet.t(String.t()) | nil,
          in_progress: MapSet.t(String.t()) | nil,
          evidence: MapSet.t(String.t()) | nil,
          skills: %{optional(atom()) => non_neg_integer()},
          facilities: MapSet.t(atom()) | nil,
          manufacturing: MapSet.t(String.t()) | nil
        }

  @doc """
  Build a knowledge model, accepting plain lists for any set-valued field.

  Fields left out default to empty rather than to absent, so a partially
  assembled model never reads as "knows everything".
  """
  @spec new(keyword() | map()) :: t()
  def new(fields \\ []) do
    fields = Map.new(fields)

    %__MODULE__{
      researched: set(Map.get(fields, :researched)),
      in_progress: set(Map.get(fields, :in_progress)),
      evidence: set(Map.get(fields, :evidence)),
      skills: Map.get(fields, :skills) || %{},
      facilities: set(Map.get(fields, :facilities)),
      manufacturing: set(Map.get(fields, :manufacturing))
    }
  end

  @doc "Normalize a model whose set fields may have been left nil."
  @spec normalize(t()) :: t()
  def normalize(%__MODULE__{} = knowledge) do
    %__MODULE__{
      knowledge
      | researched: set(knowledge.researched),
        in_progress: set(knowledge.in_progress),
        evidence: set(knowledge.evidence),
        skills: knowledge.skills || %{},
        facilities: set(knowledge.facilities),
        manufacturing: set(knowledge.manufacturing)
    }
  end

  defp set(nil), do: MapSet.new()
  defp set(%MapSet{} = value), do: value
  defp set(enumerable), do: MapSet.new(enumerable)
end
