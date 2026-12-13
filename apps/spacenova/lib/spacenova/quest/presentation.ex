defmodule SpaceNova.Quest.Presentation do
  @moduledoc """
  Content-driven presentation of a personal mission. The existing story HUD
  protocol is reused; completion refers to the mission, not the whole chapter.
  """

  alias SpaceNova.Quest.{Campaign, Engine, LocalContact, Registry, State}

  def story(mission, %State{} = state, registry, receipt) do
    checks =
      Enum.map(mission.objectives, fn objective ->
        %{
          label: objective_label(objective, registry),
          done: MapSet.member?(state.completed, objective.id)
        }
      end)

    count = Enum.count(checks, & &1.done)
    total = length(checks) + if(Campaign.settlement_objective(mission), do: 1, else: 2)
    completed? = state.status == :completed

    step =
      case state.status do
        :available -> 1
        :active -> count + 2
        :completed -> total
      end

    content = mission.presentation
    prompt = prompt(mission, state)
    remote = LocalContact.next_objective(mission, state)

    %{
      chapter: mission.chapter,
      chapter_title: "#{content.chapter_title} · #{mission.title}",
      mission_id: mission.id,
      step: step,
      total_steps: total,
      complete: completed?,
      skipped: false,
      can_skip: false,
      license: true,
      reward: if(completed? and is_map(receipt), do: %{credits: receipt.credits}, else: nil),
      prompt: %{
        speaker: content.speaker,
        station: content.station,
        text: prompt.text,
        objective: remote_objective(remote, prompt.objective),
        checks: checks,
        action: remote_action(remote)
      }
    }
  end

  defp objective_label(%{event: "combat_resolved", label: label}, _registry), do: label

  defp objective_label(objective, registry) do
    contact = objective.contact
    {:ok, npc} = Registry.fetch(registry, contact.station, contact.npc)

    topic =
      if objective.event == "fee_confirmed",
        do: objective.fee.preview.topic,
        else: contact.topic

    {:ok, definition} = Registry.topic(registry, contact.station, contact.npc, topic)
    "#{npc.name}: #{definition.label}"
  end

  def greeting(mission, %State{} = state), do: prompt(mission, state).text

  defp remote_objective({_, entry}, _fallback),
    do: "Travel to #{entry.location_name} and contact #{entry.name}"

  defp remote_objective(nil, fallback), do: fallback

  defp remote_action({_, entry}),
    do: %{id: "contact_story", label: "Contact #{entry.name}"}

  defp remote_action(nil), do: nil

  defp prompt(mission, %State{status: :active} = state) do
    if Engine.ready_to_settle?(mission, state),
      do: mission.presentation.ready,
      else: mission.presentation.active
  end

  defp prompt(mission, %State{status: status}), do: Map.fetch!(mission.presentation, status)
end
