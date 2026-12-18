defmodule SpaceNova.World.ClaimAccess do
  @moduledoc """
  Who may use what on a territorial claim.

  Three tiers are planned: the owner, named associates invited to a single
  claim, and the owner's guild. Only the owner exists today. Every caller asks
  through `tier/2`, so widening access later is a change to this module alone
  and never to the construction or storage paths that consult it.
  """

  @doc "The caller's standing on a claim row."
  def tier(user_id, %{user_id: owner}) when is_integer(user_id) and is_integer(owner) do
    if user_id == owner, do: :owner, else: :none
  end

  def tier(_, _), do: :none

  @doc """
  Whether a standing may open base storage and move things through it.

  Associates and guild members are admitted here once the roster exists, which
  is the whole point of separating storage access from building.
  """
  def may_use_storage?(tier), do: tier in [:owner, :associate, :guild]

  @doc "Whether a standing may build or demolish. Only ever the owner."
  def may_build?(tier), do: tier == :owner
end
