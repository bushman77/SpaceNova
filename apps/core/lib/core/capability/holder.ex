defmodule Core.Capability.Holder do
  @moduledoc """
  What one pilot has, assembled by the server from persisted state.

  Never accepted from a client. A client that could describe its own holdings
  could describe itself into manufacturing anything.

  The separation this struct makes is the point of section 5. `owned` and
  `equipped` say what the pilot has; `technologies` and `skills` say what they
  understand. Nothing moves between the two: receiving a suit adds to `owned`
  and adds nothing to `technologies`, which is exactly why the recipient can
  wear it and cannot build another.

  * `owned` - item instance ids the pilot owns, with the subject id they are of
  * `equipped` - subject ids currently equipped, by slot
  * `condition` - instance id to condition, 0.0 to 1.0
  * `technologies` - researched technology ids
  * `skills` - competency per discipline
  * `facilities` - facility kinds the pilot can currently use
  * `materials` - item ids to quantity available for consumption
  * `transfer_permission` - whether the pilot may transfer what they own
  """

  defstruct owned: %{},
            equipped: %{},
            condition: %{},
            technologies: nil,
            skills: %{},
            facilities: nil,
            materials: %{},
            transfer_permission: true

  @type t :: %__MODULE__{
          owned: %{optional(String.t()) => String.t()},
          equipped: %{optional(atom()) => String.t()},
          condition: %{optional(String.t()) => float()},
          technologies: MapSet.t(String.t()) | nil,
          skills: %{optional(atom()) => non_neg_integer()},
          facilities: MapSet.t(atom()) | nil,
          materials: %{optional(String.t()) => non_neg_integer()},
          transfer_permission: boolean()
        }

  @doc """
  Build a holder, accepting plain lists for set-valued fields.

  Anything left out defaults to empty rather than absent, so a partly assembled
  holder never reads as capable of everything.
  """
  @spec new(keyword() | map()) :: t()
  def new(fields \\ []) do
    fields = Map.new(fields)

    %__MODULE__{
      owned: Map.get(fields, :owned) || %{},
      equipped: Map.get(fields, :equipped) || %{},
      condition: Map.get(fields, :condition) || %{},
      technologies: set(Map.get(fields, :technologies)),
      skills: Map.get(fields, :skills) || %{},
      facilities: set(Map.get(fields, :facilities)),
      materials: Map.get(fields, :materials) || %{},
      transfer_permission: Map.get(fields, :transfer_permission, true)
    }
  end

  @doc "Normalize a holder whose set fields may have been left nil."
  @spec normalize(t()) :: t()
  def normalize(%__MODULE__{} = holder) do
    %__MODULE__{
      holder
      | owned: holder.owned || %{},
        equipped: holder.equipped || %{},
        condition: holder.condition || %{},
        technologies: set(holder.technologies),
        skills: holder.skills || %{},
        facilities: set(holder.facilities),
        materials: holder.materials || %{}
    }
  end

  @doc """
  Whether the pilot owns at least one instance of a subject.

  Ownership is of instances, so the same pilot can hold two suits of the same
  design in different condition, and giving one away does not give away the
  other.
  """
  @spec owns?(t(), String.t()) :: boolean()
  def owns?(%__MODULE__{} = holder, subject_id) do
    holder |> normalize() |> Map.fetch!(:owned) |> Enum.any?(fn {_instance, id} -> id == subject_id end)
  end

  @doc "Instance ids the pilot owns of a given subject."
  @spec instances_of(t(), String.t()) :: [String.t()]
  def instances_of(%__MODULE__{} = holder, subject_id) do
    holder
    |> normalize()
    |> Map.fetch!(:owned)
    |> Enum.filter(fn {_instance, id} -> id == subject_id end)
    |> Enum.map(fn {instance, _id} -> instance end)
    |> Enum.sort()
  end

  defp set(nil), do: MapSet.new()
  defp set(%MapSet{} = value), do: value
  defp set(enumerable), do: MapSet.new(enumerable)
end
