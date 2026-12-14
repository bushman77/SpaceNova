defmodule SpaceNova.SkillsTest do
  use SpaceNova.DataCase, async: true

  import SpaceNova.AccountsFixtures

  alias Core.Skills.Catalog
  alias SpaceNova.Skills
  alias SpaceNova.Skills.PlayerSkill

  setup do
    %{pilot: player_account_fixture()}
  end

  describe "competency" do
    test "an untrained discipline reads as zero, not as missing", %{pilot: pilot} do
      assert Skills.competency(pilot.id, :mining) == 0
      assert Skills.competencies(pilot.id) == %{}
    end

    test "an unrecognized discipline reads as zero and is never created", %{pilot: pilot} do
      assert Skills.competency(pilot.id, :alchemy) == 0
      assert Skills.competency(pilot.id, "mining") == 0
      assert Repo.aggregate(PlayerSkill, :count) == 0
    end

    test "is reported per discipline and never pooled", %{pilot: pilot} do
      assert {:ok, 3} = Skills.set_competency(pilot.id, :mining, 3)
      assert {:ok, 5} = Skills.set_competency(pilot.id, :metallurgy, 5)

      assert Skills.competency(pilot.id, :mining) == 3
      assert Skills.competency(pilot.id, :metallurgy) == 5
      assert Skills.competency(pilot.id, :piloting) == 0
      assert Skills.competencies(pilot.id) == %{mining: 3, metallurgy: 5}
    end

    test "belongs to one pilot and does not leak to another", %{pilot: pilot} do
      other = player_account_fixture()
      assert {:ok, 4} = Skills.set_competency(pilot.id, :mining, 4)

      assert Skills.competency(other.id, :mining) == 0
      assert Skills.competencies(other.id) == %{}
    end

    test "a stored discipline the catalog no longer knows is ignored, not revived", %{pilot: pilot} do
      now = DateTime.utc_now()

      Repo.insert!(%PlayerSkill{
        user_id: pilot.id,
        discipline: "alchemy",
        level: 7,
        practice_events: 0,
        inserted_at: now,
        updated_at: now
      })

      assert Skills.competencies(pilot.id) == %{}
    end
  end

  describe "setting competency" do
    test "clamps above the discipline ceiling rather than storing it", %{pilot: pilot} do
      {:ok, ceiling} = Catalog.max_level(:mining)

      assert {:ok, ^ceiling} = Skills.set_competency(pilot.id, :mining, ceiling + 50)
      assert Skills.competency(pilot.id, :mining) == ceiling
    end

    test "clamps below zero rather than storing a negative", %{pilot: pilot} do
      assert {:ok, 0} = Skills.set_competency(pilot.id, :mining, -5)
      assert Skills.competency(pilot.id, :mining) == 0
    end

    test "updates in place rather than adding a second row", %{pilot: pilot} do
      assert {:ok, 2} = Skills.set_competency(pilot.id, :mining, 2)
      assert {:ok, 6} = Skills.set_competency(pilot.id, :mining, 6)

      assert Skills.competency(pilot.id, :mining) == 6
      assert Repo.aggregate(PlayerSkill, :count) == 1
    end

    test "refuses an unrecognized discipline", %{pilot: pilot} do
      assert Skills.set_competency(pilot.id, :alchemy, 3) == {:error, :unknown_discipline}
      assert Repo.aggregate(PlayerSkill, :count) == 0
    end

    test "refuses a malformed request", %{pilot: pilot} do
      assert Skills.set_competency(pilot.id, :mining, 1.5) == {:error, :invalid_competency}
      assert Skills.set_competency(0, :mining, 1) == {:error, :invalid_competency}
    end
  end

  describe "practice" do
    test "accumulates per discipline", %{pilot: pilot} do
      assert {:ok, 1} = Skills.record_practice(pilot.id, :mining)
      assert {:ok, 4} = Skills.record_practice(pilot.id, :mining, 3)
      assert {:ok, 2} = Skills.record_practice(pilot.id, :metallurgy, 2)

      assert Repo.aggregate(PlayerSkill, :count) == 2
    end

    test "never changes a level, because the advancement curve is not designed", %{pilot: pilot} do
      assert {:ok, 100} = Skills.record_practice(pilot.id, :mining, 100)
      assert Skills.competency(pilot.id, :mining) == 0
    end

    test "does not disturb a competency that was already set", %{pilot: pilot} do
      assert {:ok, 4} = Skills.set_competency(pilot.id, :mining, 4)
      assert {:ok, 7} = Skills.record_practice(pilot.id, :mining, 7)

      assert Skills.competency(pilot.id, :mining) == 4
    end

    test "refuses an unrecognized discipline and a non-positive count", %{pilot: pilot} do
      assert Skills.record_practice(pilot.id, :alchemy, 1) == {:error, :unknown_discipline}
      assert Skills.record_practice(pilot.id, :mining, 0) == {:error, :invalid_practice}
      assert Skills.record_practice(pilot.id, :mining, -2) == {:error, :invalid_practice}
      assert Repo.aggregate(PlayerSkill, :count) == 0
    end
  end

  test "the context exposes no overall competency figure", %{pilot: _pilot} do
    # Guards section 4: advancement must not collapse into a single number.
    refute function_exported?(Skills, :total_competency, 1)
    refute function_exported?(Skills, :character_level, 1)
    refute function_exported?(Skills, :experience, 1)
  end
end
