defmodule SpaceNova.Story.Gateway do
  @moduledoc """
  Per-pilot introduction to the Gateway yard. The channel supplies a freshly
  range-checked station reply and the offer from the previous dialogue turn.
  This record grants neither a ship nor campaign progress.
  """
  import Ecto.Query
  alias Core.Inventory.CutterPower
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.IndustrialInventory
  alias SpaceNova.IndustrialInventory.Grant
  alias SpaceNova.Repo
  alias SpaceNova.Story.Progress
  alias SpaceNova.World.SurfaceGathering

  @chapter "sol.groundside.gateway"
  @region "sol:surface:earth:arrival_site"

  @steps %{
    1 => {"return_shuttle", "gateway.report", "Accept · Report to the Yard",
          "E / R3 · Find the blue attendant inside the Shuttle Terminal, northwest of the pad.",
          "The recovery yard needs a pair of hands. Can you check in with the supervisor in orange at the Freight Depot, east of here?"},
    2 => {"yard_supervisor", "gateway.check_in", "Check in with the yard",
          "Report to the Yard · Meet the orange supervisor inside the Freight Depot, east of the terminal.",
          "Here for the yard shift? I'll put your name on the roster."},
    3 => {"yard_supervisor", "gateway.tools", "Accept · Tool Check",
          "Ask the Yard Supervisor at the Freight Depot about Tool Check.",
          "You'll need a Basic Power Pack and a Basic Cutter. Build or use your own, then show Anika your working kit. Ask me for the parts list."},
    4 => {"anika_rao", "gateway.inspect", "Show Anika your equipment",
          "Tool Check · Equip a charged pack and cutter. See Anika in green inside the Research Facility north of the depot.",
          "Let me check the pack and the cutter. Either hand is fine."},
    5 => {"anika_rao", "gateway.cut", "Accept · First Cut",
          "Ask Anika Rao at the Research Facility about First Cut.",
          "Ready for a field test? Cut a fresh granite or iron ore deposit, then report to Elias in purple at the Inspection Office southwest of the pad. You keep the haul."},
    6 => {"elias_mercer", "gateway.certify", "Submit the extraction record",
          "First Cut · Cut a granite or iron deposit outside town. Hold on target for 3 seconds.",
          "I can sign off on a powered cut made since you took Anika's job."}
  }

  def snapshot(pilot) do
    if SurfaceGathering.gateway_available?(), do: objective(load(pilot))
  end

  # Only a server-generated topic may be consumed on the next request.
  def offer(%{station_id: @region, attendant_id: id, topics: topics}) do
    Enum.find_value(topics, fn
      %{id: "gateway." <> _ = topic} -> {id, topic}
      _ -> nil
    end)
  end

  def offer(_), do: nil

  def action(pilot, %{station_id: @region, attendant_id: id} = reply, topic, {id, topic}) do
    if SurfaceGathering.gateway_available?() do
      Repo.transaction(fn ->
        # Same lock as inventory settlement. A concurrent cut falls on exactly
        # one side of acceptance, and two clients cannot turn in the same job.
        Repo.one!(from a in PlayerAccount, where: a.id == ^pilot, lock: "FOR UPDATE")
        row = load(pilot)

        case @steps[row.step] do
          {^id, ^topic, _, _, _} ->
            {next, message} = advance(row)
            decorate(reply, next, message)

          _ ->
            Repo.rollback(:quest_offer_expired)
        end
      end)
    else
      {:error, :quest_offer_expired}
    end
  end

  def action(_, _, _, _), do: {:error, :quest_offer_required}

  def dialogue(pilot, %{station_id: @region} = reply) do
    if SurfaceGathering.gateway_available?(),
      do: decorate(reply, load(pilot), reply.message),
      else: reply
  end

  def dialogue(_, reply), do: reply

  defp load(pilot) do
    Repo.get_by(Progress, user_id: pilot, chapter: @chapter) ||
      %Progress{user_id: pilot, chapter: @chapter}
  end

  defp objective(%{step: 7}), do: %{step: 7, hint: "Yard training complete", complete: true}

  defp objective(row) do
    {_, _, _, hint, _} = Map.fetch!(@steps, row.step)

    hint =
      if row.step == 6 and extracted?(row),
        do: "First Cut · See Elias in the Inspection Office southwest of the pad. Enter from the south.",
        else: hint

    %{step: row.step, hint: hint, complete: false}
  end

  defp decorate(reply, row, message) do
    goal = objective(row)
    reply = Map.put(reply, :gateway, goal)

    case @steps[row.step] do
      {id, topic, label, _, text} when id == reply.attendant_id ->
        choices = [%{id: topic, label: label} | reply.topics]
        %{reply | message: message <> " " <> text, topics: choices}

      nil ->
        %{reply | message: message}

      _ ->
        %{reply | message: message <> " " <> goal.hint}
    end
  end

  defp advance(%{step: 1} = row), do: save(row, "You're on the list.")
  defp advance(%{step: 2} = row), do: save(row, "Welcome to the recovery crew.")
  defp advance(%{step: 3} = row), do: save(row, "Tool Check is yours.")

  defp advance(%{step: 4} = row) do
    {:ok, %{entries: entries}} = IndustrialInventory.personal_snapshot(row.user_id)

    if Enum.any?(["primary", "secondary"], &match?({:ok, _}, CutterPower.ready(entries, &1))) do
      save(row, "Both systems check out.")
    else
      {row, "Equip a working Basic Cutter and Basic Power Pack. Press R here to recharge, then try again."}
    end
  end

  defp advance(%{step: 5} = row) do
    flags = Map.put(row.flags, "cut_baseline", latest_cut(row.user_id))
    save(row, "I've started your field log.", flags)
  end

  defp advance(%{step: 6} = row) do
    if extracted?(row),
      do: save(row, "First Cut verified. Your yard training is signed off. Keep the material."),
      else: {row, "No new cut yet. Aim within four metres and hold steady for three seconds."}
  end

  # Only completed powered deposits issue these grants. Loose granite uses a
  # distinct node prefix. Grant IDs survive spending or moving the material.
  defp latest_cut(pilot) do
    Repo.one(
      from g in Grant,
        where: g.user_id == ^pilot,
        where:
          like(g.source_key, "groundside-gather-v2:hab-v1-granite-%") or
            like(g.source_key, "groundside-gather-v2:hab-v1-iron_ore-%"),
        select: max(g.id)
    ) || 0
  end

  defp extracted?(row), do: latest_cut(row.user_id) > Map.fetch!(row.flags, "cut_baseline")

  defp save(row, message), do: save(row, message, row.flags)

  defp save(row, message, flags) do
    now = DateTime.utc_now()
    step = row.step + 1
    times = Map.put(row.step_times, Integer.to_string(step), DateTime.to_iso8601(now))

    saved =
      row
      |> Ecto.Changeset.change(
        step: step,
        flags: flags,
        step_times: times,
        step_started_at: now,
        completed_at: if(step == 7, do: now)
      )
      |> Repo.insert_or_update!()

    {saved, message}
  end
end
