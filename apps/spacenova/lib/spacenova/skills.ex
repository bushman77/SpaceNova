defmodule SpaceNova.Skills do
  @moduledoc """
  Server-authoritative personal competency, one discipline at a time.

  Every function here is scoped to a single discipline. There is no operation
  that returns, sets or sums a pilot's competency overall, because no such
  quantity exists: section 4 of the game direction rules out a universal
  progression number, and the absence of an API for one is how that rule is
  kept rather than merely stated.

  Levels are clamped by `Core.Skills.Catalog` before they are written, so an
  out-of-range value is corrected rather than stored, and an unrecognized
  discipline is refused rather than silently created.

  Advancement is not implemented. `record_practice/3` counts that a pilot did a
  discipline's work and deliberately does not change their level: the
  advancement curve is still to be balanced (section 37). A practice count is
  not experience — it is scoped to one discipline, never pooled, never spent
  and never transferable.
  """

  import Ecto.Query, warn: false

  alias Core.Skills.Catalog, as: Catalog
  alias SpaceNova.Repo
  alias SpaceNova.Skills.PlayerSkill

  @doc """
  Every competency this pilot holds, as `%{discipline => level}`.

  Disciplines the pilot has never practised are absent rather than present at
  zero. Use `competency/2`, which reports untrained as zero.
  """
  @spec competencies(pos_integer()) :: %{optional(atom()) => non_neg_integer()}
  def competencies(user_id) when is_integer(user_id) do
    from(skill in PlayerSkill, where: skill.user_id == ^user_id)
    |> Repo.all()
    |> Enum.reduce(%{}, fn skill, acc ->
      case discipline_id(skill.discipline) do
        nil -> acc
        id -> Map.put(acc, id, skill.level)
      end
    end)
  end

  def competencies(_user_id), do: %{}

  @doc "Recorded work by discipline, without turning it into competency or a shared pool."
  def practice_counts(user_id) when is_integer(user_id) do
    from(skill in PlayerSkill,
      where: skill.user_id == ^user_id,
      select: {skill.discipline, skill.practice_events}
    )
    |> Repo.all()
    |> Enum.reduce(%{}, fn {name, count}, acc ->
      case discipline_id(name) do
        nil -> acc
        id -> Map.put(acc, id, count)
      end
    end)
  end

  def practice_counts(_), do: %{}

  @doc "This pilot's level in one discipline. Untrained is zero, not absent."
  @spec competency(pos_integer(), atom()) :: non_neg_integer()
  def competency(user_id, discipline) when is_integer(user_id) do
    with true <- Catalog.discipline?(discipline),
         %PlayerSkill{level: level} <- fetch_row(user_id, discipline) do
      level
    else
      _untrained_or_unknown -> 0
    end
  end

  def competency(_user_id, _discipline), do: 0

  @doc """
  Record that a pilot did `count` units of a discipline's work.

  This never changes a level. It exists so that advancement, once designed, has
  an honest record to be derived from, and so that the record is per discipline
  from the start rather than a pool that would later have to be unpicked.
  """
  @spec record_practice(pos_integer(), atom(), pos_integer()) ::
          {:ok, non_neg_integer()} | {:error, atom()}
  def record_practice(user_id, discipline, count \\ 1)

  def record_practice(user_id, discipline, count)
      when is_integer(user_id) and user_id > 0 and is_integer(count) and count > 0 do
    if Catalog.discipline?(discipline) do
      now = timestamp()
      name = Atom.to_string(discipline)

      %PlayerSkill{
        user_id: user_id,
        discipline: name,
        level: 0,
        practice_events: count,
        inserted_at: now,
        updated_at: now
      }
      |> Repo.insert(
        on_conflict: [inc: [practice_events: count], set: [updated_at: now]],
        conflict_target: [:user_id, :discipline],
        returning: true
      )
      |> case do
        {:ok, %PlayerSkill{practice_events: total}} -> {:ok, total}
        {:error, _changeset} -> {:error, :practice_not_recorded}
      end
    else
      {:error, :unknown_discipline}
    end
  end

  def record_practice(_user_id, _discipline, _count), do: {:error, :invalid_practice}

  @doc """
  Set a pilot's competency in one discipline, clamped to that discipline's
  range.

  Authoritative and server-owned. A client never supplies a level; this is
  called by whatever rule decides competency was earned, and that rule does not
  exist yet.
  """
  @spec set_competency(pos_integer(), atom(), integer()) ::
          {:ok, non_neg_integer()} | {:error, atom()}
  def set_competency(user_id, discipline, level)
      when is_integer(user_id) and user_id > 0 and is_integer(level) do
    if Catalog.discipline?(discipline) do
      now = timestamp()
      clamped = Catalog.clamp_level(discipline, level)

      %PlayerSkill{
        user_id: user_id,
        discipline: Atom.to_string(discipline),
        level: clamped,
        practice_events: 0,
        inserted_at: now,
        updated_at: now
      }
      |> Repo.insert(
        on_conflict: [set: [level: clamped, updated_at: now]],
        conflict_target: [:user_id, :discipline],
        returning: true
      )
      |> case do
        {:ok, %PlayerSkill{level: stored}} -> {:ok, stored}
        {:error, _changeset} -> {:error, :competency_not_set}
      end
    else
      {:error, :unknown_discipline}
    end
  end

  def set_competency(_user_id, _discipline, _level), do: {:error, :invalid_competency}

  defp fetch_row(user_id, discipline) do
    Repo.get_by(PlayerSkill, user_id: user_id, discipline: Atom.to_string(discipline))
  end

  # Resolves a stored name against the catalog rather than calling
  # String.to_atom on database content. An unrecognized name yields nil and its
  # row is ignored, so a discipline removed from the catalog cannot be revived
  # as an atom by reading an old row.
  defp discipline_id(name) when is_binary(name) do
    Enum.find(Catalog.ids(), fn id -> Atom.to_string(id) == name end)
  end

  defp discipline_id(_name), do: nil

  defp timestamp, do: DateTime.utc_now()
end
