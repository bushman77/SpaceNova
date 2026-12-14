defmodule SpaceNova.Research do
  @moduledoc """
  Server-authoritative technology knowledge and discovery evidence.

  The client sends intentions. Eligibility is decided here against the
  catalog and the pilot's persisted state, never against anything a client
  claims about itself.

  Three rules are enforced structurally rather than by care:

  * **Nothing revokes knowledge.** There is no function that deletes an
    acquired technology. Section 19 forbids a catalog change silently taking
    knowledge back, so a technology removed from the design is tombstoned as
    retired in the catalog and the pilot's row keeps resolving.
  * **Grants are idempotent.** A duplicate event, a reconnect or a repeated
    dialogue cannot award the same technology or evidence twice; the unique
    indexes make the second attempt a no-op rather than a second row.
  * **Owning is not knowing.** Nothing here can be reached by acquiring an
    item. Research is acquired by researching.

  The research *lifecycle* is not implemented. `begin_research/3` and
  `complete_research/2` record that research started and finished; what happens
  between them — duration, sample consumption, prototype validation, whether it
  continues while offline, whether pilots can collaborate — is a set of open
  decisions in section 37 and is deliberately not prejudged here.
  """

  import Ecto.Query, warn: false

  alias Core.Technology.{Catalog, Knowledge, Visibility}
  alias SpaceNova.Repo
  alias SpaceNova.Research.{PlayerDiscovery, PlayerTechnology}
  alias SpaceNova.Skills

  @in_progress "in_progress"
  @researched "researched"

  @doc """
  Assemble this pilot's knowledge for the technology graph.

  `facilities` and `manufacturing` are empty: no facility can be built, placed
  or powered yet, and no production system reports what a pilot could
  manufacture. They are present so callers already pass a complete model, and
  so that a technology requiring a laboratory correctly reports as not yet
  eligible rather than quietly skipping the requirement.
  """
  @spec knowledge(pos_integer()) :: Knowledge.t()
  def knowledge(user_id) when is_integer(user_id) do
    rows =
      from(technology in PlayerTechnology, where: technology.user_id == ^user_id)
      |> Repo.all()

    evidence =
      from(discovery in PlayerDiscovery,
        where: discovery.user_id == ^user_id,
        select: discovery.evidence_id
      )
      |> Repo.all()

    Knowledge.new(
      researched: for(row <- rows, row.status == @researched, do: row.technology_id),
      in_progress: for(row <- rows, row.status == @in_progress, do: row.technology_id),
      evidence: evidence,
      skills: Skills.competencies(user_id),
      facilities: [],
      manufacturing: []
    )
  end

  def knowledge(_user_id), do: Knowledge.new()

  @doc "Whether this pilot has acquired a technology."
  @spec researched?(pos_integer(), String.t()) :: boolean()
  def researched?(user_id, technology_id) when is_integer(user_id) and is_binary(technology_id) do
    case Repo.get_by(PlayerTechnology, user_id: user_id, technology_id: technology_id) do
      %PlayerTechnology{status: @researched} -> true
      _other -> false
    end
  end

  def researched?(_user_id, _technology_id), do: false

  @doc """
  Record a piece of discovery evidence: an analyzed sample, a recovered
  schematic, a validated prototype, a quest finding.

  Idempotent. Recording the same evidence again succeeds and changes nothing,
  because the same discovery arriving twice is a transport fact, not a second
  discovery.
  """
  @spec record_evidence(pos_integer(), String.t(), String.t() | nil) ::
          {:ok, :recorded} | {:ok, :already_held} | {:error, atom()}
  def record_evidence(user_id, evidence_id, source \\ nil)

  def record_evidence(user_id, evidence_id, source)
      when is_integer(user_id) and user_id > 0 and is_binary(evidence_id) do
    if String.trim(evidence_id) == "" do
      {:error, :invalid_evidence}
    else
      now = timestamp()

      %PlayerDiscovery{
        user_id: user_id,
        evidence_id: evidence_id,
        source: source,
        recorded_at: now,
        inserted_at: now,
        updated_at: now
      }
      |> Repo.insert(on_conflict: :nothing, conflict_target: [:user_id, :evidence_id])
      |> case do
        {:ok, %PlayerDiscovery{id: nil}} -> {:ok, :already_held}
        {:ok, %PlayerDiscovery{}} -> {:ok, :recorded}
        {:error, _changeset} -> {:error, :evidence_not_recorded}
      end
    end
  end

  def record_evidence(_user_id, _evidence_id, _source), do: {:error, :invalid_evidence}

  @doc """
  Begin researching a technology, if the pilot is actually eligible.

  Eligibility is checked server-side against the catalog: prerequisites,
  evidence, facility and per-discipline skill requirements. A technology the
  pilot cannot see is refused as unknown rather than as ineligible, so a probe
  cannot distinguish "does not exist" from "exists but is hidden from you".
  """
  @spec begin_research(pos_integer(), String.t(), keyword()) ::
          {:ok, :started} | {:ok, :already_started} | {:ok, :already_researched} | {:error, atom()}
  def begin_research(user_id, technology_id, opts \\ [])

  def begin_research(user_id, technology_id, opts)
      when is_integer(user_id) and user_id > 0 and is_binary(technology_id) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    case Catalog.fetch(technology_id, catalog) do
      :error ->
        {:error, :unknown_technology}

      {:ok, definition} ->
        # Decided from the pilot's visible state, so this agrees with what the
        # interface shows by construction. Checking discovery and eligibility
        # separately here would let a retired technology report as ineligible
        # while the graph reports it as undiscovered, and that difference is
        # exactly what a probe reads to learn an identity exists.
        case Visibility.state(definition, knowledge(user_id), opts) do
          :undiscovered -> {:error, :unknown_technology}
          :opportunity -> {:error, :not_eligible}
          :in_progress -> {:ok, :already_started}
          :researched -> {:ok, :already_researched}
          :manufacturable -> {:ok, :already_researched}
          :eligible -> start(user_id, technology_id)
        end
    end
  end

  def begin_research(_user_id, _technology_id, _opts), do: {:error, :invalid_request}

  @doc """
  Complete research that is in progress.

  Idempotent: completing already-completed research succeeds and changes
  nothing. Research that was never started is refused rather than granted, so a
  stray completion event cannot award a technology the pilot never began.
  """
  @spec complete_research(pos_integer(), String.t()) ::
          {:ok, :researched} | {:ok, :already_researched} | {:error, atom()}
  def complete_research(user_id, technology_id)
      when is_integer(user_id) and user_id > 0 and is_binary(technology_id) do
    now = timestamp()

    {count, _returned} =
      from(technology in PlayerTechnology,
        where:
          technology.user_id == ^user_id and
            technology.technology_id == ^technology_id and
            technology.status == @in_progress
      )
      |> Repo.update_all(set: [status: @researched, researched_at: now, updated_at: now])

    cond do
      count > 0 -> {:ok, :researched}
      researched?(user_id, technology_id) -> {:ok, :already_researched}
      true -> {:error, :not_in_progress}
    end
  end

  def complete_research(_user_id, _technology_id), do: {:error, :invalid_request}

  defp start(user_id, technology_id) do
    now = timestamp()

    %PlayerTechnology{
      user_id: user_id,
      technology_id: technology_id,
      status: @in_progress,
      started_at: now,
      inserted_at: now,
      updated_at: now
    }
    |> Repo.insert(on_conflict: :nothing, conflict_target: [:user_id, :technology_id])
    |> case do
      {:ok, %PlayerTechnology{id: nil}} -> {:ok, :already_started}
      {:ok, %PlayerTechnology{}} -> {:ok, :started}
      {:error, _changeset} -> {:error, :research_not_started}
    end
  end

  defp timestamp, do: DateTime.utc_now()
end
