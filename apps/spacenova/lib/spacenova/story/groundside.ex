defmodule SpaceNova.Story.Groundside do
  @moduledoc """
  Pure, non-activated opening chapter for new pilots. Events are emitted only
  after the owning server component confirms an action. This module grants
  nothing itself; a future persistence adapter must commit effects and state
  in one transaction and verify flight against the actual released hull.

  Seven active steps, completion at eight (within the existing 1..10 database
  constraint). First Run's identifiers, steps and reward are untouched.

  The December 15 opening supersedes the locker-issued suit and cutter in the
  original draft. Step 2 now expects a crafting-aware objective: the pilot
  crafts a Basic Power Pack and a Basic Cutter from gathered materials, rather
  than drawing equipment from a locker.
  """

  @chapter "sol.groundside"
  @complete 8
  @airworthy "sol.groundside:airworthy"
  @fabrication "sol.groundside:first_fabrication"

  @ross "Dispatcher Halden Ross"
  @supervisor "Yard Supervisor"

  def chapter, do: @chapter
  def complete_step, do: @complete
  def airworthy_reward, do: @airworthy
  def fabrication_reward, do: @fabrication

  @spec new(pos_integer()) :: map()
  def new(pilot_id) when is_integer(pilot_id) and pilot_id > 0,
    do: %{chapter: @chapter, pilot_id: pilot_id, step: 1, flags: %{}, skipped: false}

  @doc """
  Default to the legacy path. A future registration service must explicitly
  mark new cohorts; an absent prologue row alone is not evidence of a new
  account. A pilot who has ever started First Run is always grandfathered.
  """
  def entry_path(%{prologue_exists: true}), do: :legacy
  def entry_path(%{groundside_complete: true}), do: :first_run

  def entry_path(%{new_pilot_cohort: true, groundside_enabled: true, commissioned: true}),
    do: :groundside

  def entry_path(%{new_pilot_cohort: true, groundside_started: true}),
    do: :groundside_recovery

  def entry_path(_), do: :legacy

  @doc "Cheap pre-check so channels skip events this step cannot use."
  @spec wants?(map() | nil, atom()) :: boolean()
  def wants?(nil, _kind), do: false
  def wants?(%{skipped: true}, _kind), do: false
  def wants?(%{step: @complete}, _kind), do: false
  def wants?(%{step: step}, :accept), do: step in [1, 3, 5]
  def wants?(%{step: step}, :yard_reached), do: step == 1
  def wants?(%{step: step}, :tools_crafted), do: step == 2
  def wants?(%{step: step}, :drive_surveyed), do: step == 2
  def wants?(%{step: step}, :seam_reached), do: step == 3
  def wants?(%{step: step}, :ore_extracted), do: step == 4
  def wants?(%{step: step}, :alloy_refined), do: step == 4
  def wants?(%{step: step}, :drive_researched), do: step == 5
  def wants?(%{step: step}, :drive_fabricated), do: step == 6
  def wants?(%{step: step}, :drive_fitted), do: step == 6
  def wants?(%{step: step}, :yard_signoff), do: step == 6
  def wants?(%{step: step}, :orbital_flight_confirmed), do: step == 7
  def wants?(_progress, _kind), do: false

  def apply(%{chapter: @chapter, pilot_id: pilot_id} = progress, %{pilot_id: pilot_id} = event) do
    cond do
      progress.step == @complete -> :ignore
      event.type == :resume and progress.skipped -> {:ok, %{progress | skipped: false}, []}
      progress.skipped -> :ignore
      event.type == :pause -> {:ok, %{progress | skipped: true}, []}
      true -> transition(progress, event)
    end
  end

  def apply(_, _), do: :ignore

  defp transition(%{step: 1} = progress, %{type: :accept_take_the_hull}),
    do: mark(progress, "take_the_hull_accepted")

  defp transition(%{step: 1, flags: %{"take_the_hull_accepted" => true}} = progress,
         %{type: :yard_reached, commissioned: true}),
    do: advance(progress, 2)

  defp transition(%{step: 2} = progress,
         %{type: :tools_crafted, pack_crafted: true, cutter_crafted: true}),
    do: mark(progress, "tools_crafted")

  defp transition(%{step: 2, flags: %{"tools_crafted" => true}} = progress,
         %{type: :drive_surveyed, evidence_id: "drive_specification_plate", persisted: true}),
    do: advance(progress, 3)

  defp transition(%{step: 3} = progress, %{type: :accept_source_the_alloy}),
    do: mark(progress, "source_the_alloy_accepted")

  defp transition(%{step: 3, flags: %{"source_the_alloy_accepted" => true}} = progress,
         %{type: :seam_reached, commissioned: true}),
    do: advance(progress, 4)

  defp transition(%{step: 4} = progress,
         %{type: :ore_extracted, persisted: true, sufficient: true}),
    do: mark(progress, "ore_extracted")

  defp transition(%{step: 4, flags: %{"ore_extracted" => true}} = progress,
         %{type: :alloy_refined, settled: true, sufficient: true}),
    do: advance(progress, 5)

  defp transition(%{step: 5} = progress, %{type: :accept_make_it_fly}),
    do: mark(progress, "make_it_fly_accepted")

  defp transition(%{step: 5, flags: %{"make_it_fly_accepted" => true}} = progress,
         %{type: :drive_researched, validated: true, prerequisites_complete: true}),
    do: advance(progress, 6)

  defp transition(%{step: 6, flags: flags} = progress,
         %{type: :drive_fabricated, settled: true, component_id: id})
       when is_binary(id) and byte_size(id) > 0 do
    if Map.has_key?(flags, "component_id") or flags["fitted"] == true do
      :ignore
    else
      updated = %{progress | flags: Map.put(flags, "component_id", id)}
      {:ok, updated, [{:receipt, @fabrication}]}
    end
  end

  defp transition(%{step: 6, flags: %{"component_id" => id}} = progress,
         %{type: :drive_fitted, component_id: id, hull_id: hull_id, verified: true})
       when is_binary(hull_id) and byte_size(hull_id) > 0 do
    if progress.flags["fitted"] == true do
      :ignore
    else
      flags = progress.flags |> Map.put("fitted", true) |> Map.put("hull_id", hull_id)
      {:ok, %{progress | flags: flags}, []}
    end
  end

  defp transition(%{step: 6, flags: %{"fitted" => true, "hull_id" => hull_id}} = progress,
         %{type: :yard_signoff, hull_id: hull_id, verified: true}) do
    {:ok, %{progress | step: 7}, [{:release_hull_and_berth, hull_id, @airworthy}]}
  end

  defp transition(%{step: 7, flags: %{"hull_id" => hull_id}} = progress,
         %{type: :orbital_flight_confirmed, hull_id: hull_id,
           airworthy_receipt: true, owns_hull: true, in_orbit: true}),
    do: advance(progress, @complete)

  defp transition(_, _), do: :ignore

  defp mark(%{flags: flags} = progress, key) do
    if flags[key] == true,
      do: :ignore,
      else: {:ok, %{progress | flags: Map.put(flags, key, true)}, []}
  end

  defp advance(progress, step), do: {:ok, %{progress | step: step}, []}

  # -- In-character prompts ----------------------------------------------

  @doc "The one prompt for the pilot's current step (HUD and headset)."
  @spec prompt(map()) :: map()
  def prompt(%{step: 1, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "There's a SunRacer in the Gateway yard with your name on it, in the sense " <>
        "that nobody else wants it. Hull's fine. Drive's a paperweight. Company wrote " <>
        "it off two years ago and it's been taking up a berth ever since.\n\n" <>
        "Here's the deal, and it's the only one I've got. Make it fly and it's yours. " <>
        "I'll tell you what you need to know. I won't do any of it for you, and I'm not " <>
        "paying you to learn. Walk out to the yard and look it over first.",
      "Walk out to the yard and look the hull over",
      checks: [check("Accept the assignment", flags["take_the_hull_accepted"])]
    )
  end

  def prompt(%{step: 2, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "Specification plate. Good. That tells you what the part was, which is further " <>
        "than most people get before they start guessing. Read what alloy it wants.\n\n" <>
        "First you need tools. Gather salvage and fibre from the perimeter. Craft a " <>
        "Basic Power Pack and a Basic Cutter. Equip the pack and select the cutter.",
      "Craft a Basic Power Pack and a Basic Cutter",
      checks: [check("Basic Power Pack", flags["tools_crafted"]),
               check("Basic Cutter", flags["tools_crafted"])]
    )
  end

  def prompt(%{step: 3, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "Yard doesn't stock that alloy. Nobody does, down here — it's cheaper to ship " <>
        "finished parts than keep stock for a hull this old.\n\n" <>
        "There's a seam about twenty minutes out on the taxi route. Cut what you can " <>
        "carry. You'll notice you can't carry much; that's not a bug, that's a person " <>
        "with a hand tool. Bring it back and put it through the public refinery.",
      "Accept the alloy sourcing assignment",
      checks: [check("Accept the assignment", flags["source_the_alloy_accepted"])]
    )
  end

  def prompt(%{step: 4, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "Cut ore until your carry capacity is full. Then return and run it through " <>
        "the public refinery. Read the readout while it runs. That's the part " <>
        "most people skip and then wonder why their alloy comes out wrong.",
      "Cut ore at the seam and refine it",
      checks: [check("Ore extracted", flags["ore_extracted"]),
               check("Alloy refined", false)]
    )
  end

  def prompt(%{step: 5, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "You've got the alloy and you've got the plate. You still can't build the " <>
        "thing, because you don't know how it goes together. That's what the bench " <>
        "is for. Analyze both, and when it clicks you'll know it — you'll be able " <>
        "to make the part instead of looking at it.",
      "Accept the fabrication assignment",
      checks: [check("Accept the assignment", flags["make_it_fly_accepted"])]
    )
  end

  def prompt(%{step: 6, flags: flags}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "Build the component and install it. The supervisor will sign it off when " <>
        "it's seated properly.",
      "Fabricate the drive component and fit it",
      checks: [check("Component fabricated", flags["component_id"] != nil),
               check("Component fitted", flags["fitted"] == true)]
    )
  end

  def prompt(%{step: 7}) do
    line(
      @supervisor,
      "Gateway yard",
      "Huh. Seated properly, too. I've had certified fitters do worse.\n\n" <>
        "She's yours. Berth fees are yours now as well, so I'd get her off my pad.",
      "Board the SunRacer and take her up"
    )
  end

  def prompt(%{step: @complete}) do
    line(
      @ross,
      "Helios dispatch, Earth orbit",
      "That's a ship you built, more or less. Don't get sentimental, it's still " <>
        "a SunRacer.\n\n" <>
        "Now — I've got three crates of medical supplies that need to be on Mars, " <>
        "and a berth that needs clearing. Interested?",
      "Groundside complete. First Run awaits."
    )
  end

  defp line(speaker, station, text, objective, opts \\ []) do
    %{
      speaker: speaker,
      station: station,
      text: text,
      objective: objective,
      checks: Keyword.get(opts, :checks, []),
      action: Keyword.get(opts, :action)
    }
  end

  defp check(label, done), do: %{label: label, done: done == true}

  # -- Station dialogue -----------------------------------------------------

  @doc "Extra story topics an attendant offers at the pilot's current step."
  @spec topics(map() | nil, String.t()) :: [map()]
  def topics(nil, _attendant), do: []
  def topics(%{skipped: true}, _attendant), do: []

  def topics(%{step: 1, flags: flags}, "return_shuttle") do
    if flags["take_the_hull_accepted"] != true do
      [%{id: "groundside.accept_take_the_hull", label: "Accept · Take the Hull"}]
    else
      []
    end
  end

  def topics(%{step: 3, flags: flags}, "return_shuttle") do
    if flags["source_the_alloy_accepted"] != true do
      [%{id: "groundside.accept_source_the_alloy", label: "Accept · Source the Alloy"}]
    else
      []
    end
  end

  def topics(%{step: 5, flags: flags}, "return_shuttle") do
    if flags["make_it_fly_accepted"] != true do
      [%{id: "groundside.accept_make_it_fly", label: "Accept · Make It Fly"}]
    else
      []
    end
  end

  def topics(%{step: 6, flags: flags}, "yard_supervisor") do
    if flags["fitted"] == true and flags["signed_off"] != true do
      [%{id: "groundside.yard_signoff", label: "Request yard sign-off"}]
    else
      []
    end
  end

  def topics(%{step: @complete}, "return_shuttle"),
    do: [%{id: "groundside.first_run_offer", label: "About the Mars run"}]

  def topics(_progress, _attendant), do: []

  @doc "The story line for a topic offered by `topics/2`, or `:error`."
  @spec dialogue(map(), String.t()) :: {:ok, String.t()} | :error
  def dialogue(progress, attendant_id) do
    if Enum.any?(topics(progress, attendant_id), &(&1.id == "story")),
      do: {:ok, dialogue_text(progress, attendant_id)},
      else: :error
  end

  defp dialogue_text(_progress, "return_shuttle"),
    do: "The shuttle is ready when you are."

  defp dialogue_text(_progress, "yard_supervisor"),
    do: "Bring it in. I'll check the seating."

  # -- Public state ---------------------------------------------------------

  @doc "Client-facing story state (HUD prompt, checks, reward)."
  @spec public(map()) :: map()
  def public(%{step: step, flags: _flags, skipped: skipped} = progress) do
    complete = step == @complete

    %{
      chapter: @chapter,
      step: min(step, 7),
      total_steps: 7,
      complete: complete,
      skipped: skipped,
      prompt: if(skipped, do: nil, else: prompt(progress)),
      license: false,
      reward:
        if(complete,
          do: %{airworthy: @airworthy, fabrication: @fabrication},
          else: nil
        )
    }
  end

  # -- Scenes ---------------------------------------------------------------

  @doc "Read-only scene for a committed step transition."
  @spec scene(map(), map()) :: map() | nil
  def scene(%{step: 1}, %{step: 2, skipped: false}) do
    scene_data("groundside:yard_reached", [
      line_scene(@ross, "Helios dispatch",
        "Good, you found it. Take a look at the drive housing. See if there's a " <>
          "specification plate on it — that'll tell us what we're building.")
    ])
  end

  def scene(%{step: 2}, %{step: 3, skipped: false}) do
    scene_data("groundside:drive_surveyed", [
      line_scene(@ross, "Helios dispatch",
        "Specification plate. Good. That tells you what the part was, which is further " <>
          "than most people get before they start guessing. Read what alloy it wants.")
    ])
  end

  def scene(%{step: 3}, %{step: 4, skipped: false}) do
    scene_data("groundside:seam_reached", [
      line_scene(@ross, "Helios dispatch",
        "There's the seam. Cut what you can carry. You'll notice you can't carry much; " <>
          "that's not a bug, that's a person with a hand tool.")
    ])
  end

  def scene(%{step: 4}, %{step: 5, skipped: false}) do
    scene_data("groundside:alloy_refined", [
      line_scene(@ross, "Helios dispatch",
        "Good alloy. Clean pour. Now you need to learn how the part goes together " <>
          "before you can make one.")
    ])
  end

  def scene(%{step: 5}, %{step: 6, skipped: false}) do
    scene_data("groundside:drive_researched", [
      line_scene(@ross, "Helios dispatch",
        "You've got the alloy and you've got the plate. You still can't build the " <>
          "thing, because you don't know how it goes together. That's what the bench " <>
          "is for. Analyze both, and when it clicks you'll know it.")
    ])
  end

  def scene(%{step: 6}, %{step: 7, skipped: false}) do
    scene_data("groundside:signed_off", [
      line_scene(@supervisor, "Gateway yard",
        "Huh. Seated properly, too. I've had certified fitters do worse.\n\n" <>
          "She's yours. Berth fees are yours now as well, so I'd get her off my pad.")
    ])
  end

  def scene(%{step: 7}, %{step: @complete, skipped: false}) do
    scene_data("groundside:complete", [
      line_scene(@ross, "Helios dispatch",
        "That's a ship you built, more or less. Don't get sentimental, it's still " <>
          "a SunRacer.\n\n" <>
          "Now — I've got three crates of medical supplies that need to be on Mars, " <>
          "and a berth that needs clearing. Interested?")
    ])
  end

  def scene(_, _), do: nil

  defp scene_data(id, lines), do: %{id: id, lines: lines}

  defp line_scene(speaker, channel, text),
    do: %{speaker: speaker, channel: channel, text: text}
end