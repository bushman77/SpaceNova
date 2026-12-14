defmodule Core.Skills.CatalogTest do
  use ExUnit.Case, async: true

  alias Core.Skills.Catalog, as: Skills
  alias Core.Skills.Discipline

  test "names the disciplines the direction calls for, each with its own ceiling" do
    for id <- [
          :mining,
          :construction,
          :mechanical_engineering,
          :metallurgy,
          :chemistry,
          :electronics,
          :piloting,
          :navigation,
          :aerospace_engineering,
          :energy_systems,
          :environmental_science,
          :medicine,
          :biotechnology,
          :xenoscience,
          :combat
        ] do
      assert {:ok, %Discipline{id: ^id, max_level: ceiling}} = Skills.fetch(id)
      assert is_integer(ceiling) and ceiling > 0
    end

    assert length(Skills.ids()) == length(Enum.uniq(Skills.ids()))
  end

  test "exposes no overall competency figure of any kind" do
    # Guards the central rule: advancement must not collapse into one number.
    refute function_exported?(Skills, :total_level, 1)
    refute function_exported?(Skills, :character_level, 1)
    refute function_exported?(Skills, :experience, 1)
  end

  test "refuses anything that is not a discipline" do
    for id <- [:alchemy, "mining", nil, 7, %{}] do
      assert Skills.fetch(id) == :error
      refute Skills.discipline?(id)
      assert Skills.max_level(id) == :error
    end

    assert Skills.discipline?(:mining)
  end

  describe "levels" do
    test "zero is untrained, not absent" do
      assert Skills.level?(:mining, 0)
    end

    test "are whole numbers inside the discipline's range" do
      {:ok, ceiling} = Skills.max_level(:mining)

      assert Skills.level?(:mining, ceiling)
      refute Skills.level?(:mining, ceiling + 1)
      refute Skills.level?(:mining, -1)
      refute Skills.level?(:mining, 1.5)
      refute Skills.level?(:mining, "3")
      refute Skills.level?(:alchemy, 1)
    end

    test "clamp into range rather than being stored wrong" do
      {:ok, ceiling} = Skills.max_level(:mining)

      assert Skills.clamp_level(:mining, -5) == 0
      assert Skills.clamp_level(:mining, 2) == 2
      assert Skills.clamp_level(:mining, ceiling + 100) == ceiling
    end

    test "an unrecognized discipline clamps to untrained, never to a ceiling" do
      assert Skills.clamp_level(:alchemy, 10) == 0
      assert Skills.clamp_level(:mining, "nonsense") == 0
    end
  end

  describe "bounded benefits" do
    test "run from nothing at untrained to the stated maximum at the ceiling" do
      {:ok, ceiling} = Skills.max_level(:mining)

      assert Skills.bounded_bonus(:mining, 0, 0.5) == 0.0
      assert Skills.bounded_bonus(:mining, ceiling, 0.5) == 0.5
    end

    test "never exceed the stated maximum, whatever level is claimed" do
      for level <- [-100, 0, 3, 10_000] do
        bonus = Skills.bounded_bonus(:mining, level, 0.25)
        assert bonus >= 0.0 and bonus <= 0.25
      end
    end

    test "rise with competency" do
      {:ok, ceiling} = Skills.max_level(:metallurgy)
      levels = Enum.map(0..ceiling, &Skills.bounded_bonus(:metallurgy, &1, 1.0))

      assert levels == Enum.sort(levels)
      assert Enum.uniq(levels) == levels
    end

    test "are always a float, so callers never mix integer and float arithmetic" do
      assert is_float(Skills.bounded_bonus(:mining, 0, 1))
      assert is_float(Skills.bounded_bonus(:mining, 5, 2))
    end

    test "give nothing for an unrecognized discipline or a negative maximum" do
      assert Skills.bounded_bonus(:alchemy, 10, 1.0) == 0.0
      assert Skills.bounded_bonus(:mining, 10, -1.0) == 0.0
      assert Skills.bounded_bonus(:mining, 10, "big") == 0.0
    end
  end

  test "the catalog can be replaced wholesale for balancing" do
    replacement = [%Discipline{id: :mining, name: "Mining", summary: "Only this.", max_level: 4}]

    assert {:ok, %Discipline{max_level: 4}} = Skills.fetch(:mining, replacement)
    assert Skills.fetch(:chemistry, replacement) == :error
    assert Skills.clamp_level(:mining, 99, replacement) == 4
    assert Skills.bounded_bonus(:mining, 4, 1.0, replacement) == 1.0
  end
end
