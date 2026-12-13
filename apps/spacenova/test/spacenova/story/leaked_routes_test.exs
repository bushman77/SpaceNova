defmodule SpaceNova.Story.LeakedRoutesTest do
  use ExUnit.Case, async: true
  alias SpaceNova.Story.LeakedRoutes, as: Chapter

  test "explicit acceptance, either order, no early or repeated payout" do
    initial = Chapter.new()
    assert :ignore = Chapter.apply(initial, :station_distribution)
    assert :ignore = Chapter.apply(initial, :report_distribution)
    assert {:ok, active, []} = Chapter.apply(initial, :accept_station_records)
    assert :ignore = Chapter.apply(active, :accept_station_records)

    for {first, second} <- [
          {:station_distribution, :exchange_reference},
          {:exchange_reference, :station_distribution}
        ] do
      assert {:ok, partial, []} = Chapter.apply(active, first)
      assert partial.step == 2
      assert :ignore = Chapter.apply(partial, first)
      assert :ignore = Chapter.apply(partial, :report_distribution)
      assert {:ok, ready, []} = Chapter.apply(partial, second)
      assert ready.step == 3

      assert {:ok, next, [{:story_credits, "sol.leaked_routes.station_records", 200}]} =
               Chapter.apply(ready, :report_distribution)

      assert next.step == 4
      refute Chapter.public(next).complete
      assert :ignore = Chapter.apply(next, :report_distribution)
      assert :ignore = Chapter.apply(next, :skip)
    end
  end

  test "Follow the Copy is ordered, location-gated, and pays once" do
    p =
      Map.merge(Chapter.new(), %{
        step: 4,
        flags: %{
          "station_records_complete" => true,
          "station_distribution" => true,
          "exchange_reference" => true
        }
      })

    assert :ignore = Chapter.apply(p, :dispatch_original)
    assert {:ok, earth, []} = Chapter.apply(p, :accept_follow_copy)
    assert earth.step == 5
    assert :ignore = Chapter.apply(earth, :clearing_audit)
    assert :error = Chapter.dialogue(earth, "venus_auditor", "leaked_routes.clearing_audit")
    contact = Chapter.local_contact(earth)
    assert %{location_id: "earth"} = contact

    nav = %{
      system_id: "sol",
      status: :idle,
      location_id: "earth",
      pending_encounter: nil,
      tactical_encounter: nil,
      free_flight: false,
      logout_paused: false
    }

    assert Chapter.local_contact_available?(contact, nav)

    for invalid <- [
          %{location_id: "venus"},
          %{status: :traveling},
          %{system_id: "other"},
          %{pending_encounter: %{}},
          %{tactical_encounter: %{}},
          %{free_flight: true},
          %{logout_paused: true}
        ] do
      refute Chapter.local_contact_available?(contact, Map.merge(nav, invalid))
    end

    assert {:ok, venus, []} = Chapter.apply(earth, :dispatch_original)
    assert venus.step == 6
    assert :ignore = Chapter.apply(venus, :dispatch_original)
    assert %{location_id: "venus"} = Chapter.local_contact(venus)

    assert {:ok, done, [{:story_credits, "sol.leaked_routes.follow_the_copy", 400}]} =
             Chapter.apply(venus, :clearing_audit)

    assert done.step == 7
    assert done.flags["clearing_audit"]
    refute Chapter.public(done).complete

    assert %{location_id: "venus", topic: "leaked_routes.accept_secure_record"} =
             Chapter.local_contact(done)

    assert :ignore = Chapter.apply(done, :clearing_audit)
    assert {:ok, active, []} = Chapter.apply(done, :accept_secure_record)
    assert active.step == 8
    assert %{id: "leaked_routes:follow_copy_complete"} = Chapter.scene(venus, done)
    assert nil == Chapter.scene(done, done)
  end

  test "Secure the Record requires a bound attempt, supports retries and pays only at Juno" do
    p =
      Map.merge(Chapter.new(), %{
        step: 7,
        flags: %{
          "follow_copy_complete" => true,
          "clearing_audit" => true,
          "dispatch_original" => true,
          "station_distribution" => true,
          "exchange_reference" => true
        }
      })

    assert :ignore = Chapter.apply(p, :deliver_case)
    assert {:ok, active, []} = Chapter.apply(p, :accept_secure_record)
    assert :ignore = Chapter.apply(active, {:intercept_finished, "wrong", 1, :victory})
    id = Core.Universe.StoryTraffic.intercept_id(41, 2)
    assert {:ok, armed, []} = Chapter.apply(active, {:arm_intercept, id, 2})
    assert {:ok, held, []} = Chapter.apply(armed, {:intercept_staged, id, 2})
    assert :ignore = Chapter.apply(held, {:intercept_finished, "wrong", 2, :victory})
    assert :ignore = Chapter.apply(held, {:intercept_finished, id, 1, :victory})
    assert :ignore = Chapter.apply(held, :deliver_case)
    assert {:ok, failed, []} = Chapter.apply(held, {:intercept_finished, id, 2, :retreat})
    assert failed.step == 8
    assert failed.flags["clearing_audit"]
    assert :ignore = Chapter.apply(failed, {:arm_intercept, id, 2})
    assert :ignore = Chapter.apply(failed, {:intercept_finished, id, 2, :victory})
    next_id = Core.Universe.StoryTraffic.intercept_id(41, 3)
    assert {:ok, retry, []} = Chapter.apply(failed, {:arm_intercept, next_id, 3})
    assert :ignore = Chapter.apply(retry, {:intercept_finished, id, 2, :surrender})

    for outcome <- [:surrender, :victory] do
      assert {:ok, hand_in, []} = Chapter.apply(retry, {:intercept_finished, next_id, 3, outcome})
      assert hand_in.step == 9

      assert {:ok, _, :deliver_case} =
               Chapter.dialogue(hand_in, "missions", "leaked_routes.deliver_case")

      assert {:ok, complete, [{:story_credits, "sol.leaked_routes.secure_record", 600}]} =
               Chapter.apply(hand_in, :deliver_case)

      assert complete.step == 10
      assert Chapter.public(complete).complete
      assert Chapter.juno_message(complete, "greeting") =~ "investigation is complete"
      assert Chapter.juno_message(complete, "contracts") =~ "VX-204"
      assert Chapter.juno_message(complete, "rewards") == nil
      assert Chapter.juno_message(hand_in, "greeting") == nil
      assert Chapter.topics(complete, "missions") == []
      assert :error = Chapter.dialogue(complete, "missions", "leaked_routes.deliver_case")
      assert :ignore = Chapter.apply(complete, :deliver_case)
    end
  end

  test "eligibility requires all First Run evidence and completion" do
    p = %{
      step: 10,
      skipped: false,
      flags: %{
        "data_chip" => true,
        "talked_mara" => true,
        "talked_juno" => true,
        "helios_license" => true
      }
    }

    assert Chapter.eligible?(p)
    refute Chapter.eligible?(%{p | step: 9})
    refute Chapter.eligible?(%{p | skipped: true})
    refute Chapter.eligible?(%{p | flags: Map.delete(p.flags, "data_chip")})
  end

  @complete Map.merge(Chapter.new(), %{
              step: 10,
              flags: %{
                "station_records_complete" => true,
                "station_distribution" => true,
                "exchange_reference" => true,
                "follow_copy_accepted" => true,
                "dispatch_original" => true,
                "clearing_audit" => true,
                "intercept_resolved" => true,
                "case_delivered" => true
              }
            })

  describe "closing dialogue at a forward base" do
    test "a closed case lets operations explain the charge, and nothing more" do
      assert [%{id: "leaked_routes.access_charge", label: label}] =
               Chapter.topics(@complete, "operations")

      assert label =~ "access-processing"

      assert {:ok, message, nil} =
               Chapter.dialogue(@complete, "operations", "leaked_routes.access_charge")

      # Explains the mechanism, names no suspect, and sends the lead back to
      # the investigator rather than issuing anything.
      assert message =~ "clearing house"
      assert message =~ "investigator"
      refute message =~ "VX-204"
      refute message =~ "Helios"
      refute message =~ "Merchant League"
      refute message =~ "credits"

      # A read-only topic records no progress and presents no choice.
      assert Chapter.offer_topics("leaked_routes.access_charge") == nil
      assert Chapter.apply(@complete, :access_charge) == :ignore
    end

    test "the charge is never discussed before the audit that produces it" do
      for step <- 1..9 do
        progress = %{@complete | step: step}
        assert Chapter.topics(progress, "operations") == []

        assert :error =
                 Chapter.dialogue(progress, "operations", "leaked_routes.access_charge")
      end

      # Completed, but without the audit flag there is nothing to explain.
      no_audit = %{@complete | flags: Map.delete(@complete.flags, "clearing_audit")}
      assert Chapter.topics(no_audit, "operations") == []

      assert :error =
               Chapter.dialogue(no_audit, "operations", "leaked_routes.access_charge")

      # A skipped chapter offers no story dialogue at all.
      assert Chapter.topics(%{@complete | skipped: true}, "operations") == []
    end

    test "the topic belongs to operations alone and opens no Chapter 2" do
      for contact <- ~w(missions comms trade repair resupply outfitting
                        helios_dispatch venus_auditor) do
        refute Enum.any?(
                 Chapter.topics(@complete, contact),
                 &(&1.id == "leaked_routes.access_charge")
               )
      end

      # Juno still holds the next assignment, and it is still not playable.
      assert Chapter.topics(@complete, "missions") == []
      assert Chapter.juno_message(@complete, "contracts") != nil
    end
  end
end
