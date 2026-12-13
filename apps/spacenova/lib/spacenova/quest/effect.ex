defmodule SpaceNova.Quest.Effect do
  @moduledoc """
  Whitelisted economic intents, not executed transactions. The future
  persistence adapter must commit these with the corresponding state change,
  or roll back both. Amounts are derived from validated content and trusted
  locked account facts, never from the interaction event.
  """

  def fee(objective_id, credits, balance)
      when is_integer(credits) and credits > 0 and is_integer(balance) and balance >= 0 do
    mode = if balance >= credits, do: :debit, else: :advance
    %{kind: :fee, objective_id: objective_id, mode: mode, credits: credits}
  end

  def reward(mission_id, gross, funding) do
    offset =
      Enum.reduce(funding, 0, fn
        {_id, %{mode: :advance, credits: credits}}, total -> total + credits
        _, total -> total
      end)

    %{
      kind: :reward,
      reward_id: mission_id,
      gross_credits: gross,
      advance_offset: offset,
      credited_credits: gross - offset
    }
  end
end
