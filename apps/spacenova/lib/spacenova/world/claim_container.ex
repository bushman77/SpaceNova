defmodule SpaceNova.World.ClaimContainer do
  @moduledoc """
  Base storage held by a construction fixture.

  Contents are anchored to the container identity minted when the fixture was
  built, never to the cell it stands on, so a crate rebuilt in the same place
  starts empty rather than inheriting what the previous one held. Capacity is
  read from the blueprint and is never accepted from a client.
  """

  import Ecto.Query
  alias SpaceNova.Repo
  alias SpaceNova.IndustrialInventory.{Storage, Stack}

  @doc "The storage row behind a container identity."
  def storage(id) when is_binary(id) do
    case Repo.get_by(Storage, kind: "base", anchor_id: id) do
      nil -> {:error, :container_unavailable}
      storage -> {:ok, storage}
    end
  end

  def storage(_), do: {:error, :container_unavailable}

  @doc """
  Whether a container holds nothing.

  A container that was never provisioned counts as empty: there is nothing to
  strand, so demolition should not be blocked by a missing row.
  """
  def empty?(id) when is_binary(id) do
    case storage(id) do
      {:ok, storage} ->
        Repo.aggregate(from(s in Stack, where: s.inventory_id == ^storage.id), :count) == 0

      {:error, _} ->
        true
    end
  end

  def empty?(_), do: true

  @doc "Open a reachable container and read what it holds."
  def open(user_id, claim_id, cell, facts) do
    with {:ok, claim, piece, storage} <- reach(user_id, claim_id, cell, facts) do
      view(piece, storage, claim)
    end
  end

  @doc """
  Move one stack between the pilot's pack and a reachable container.

  `direction` is `"deposit"` or `"withdraw"`. The move itself runs through the
  ordinary transfer path, which locks both storages and the account together.
  """
  def move(user_id, claim_id, cell, direction, entry_id, quantity, facts)
      when direction in ["deposit", "withdraw"] and is_binary(entry_id) and
             is_integer(quantity) and quantity > 0 do
    with {:ok, claim, piece, storage} <- reach(user_id, claim_id, cell, facts),
         {:ok, pack} <- pack(user_id),
         {from, to} <- route(direction, pack, storage),
         {:ok, :transferred} <- SpaceNova.IndustrialInventory.transfer(user_id, from.id, to.id, entry_id, quantity) do
      view(piece, storage, claim)
    end
  end

  def move(_, _, _, _, _, _, _), do: {:error, :invalid_transfer}

  defp reach(user_id, claim_id, cell, facts) do
    alias SpaceNova.World.{ClaimAccess, SurfaceEquipment, TerritorialClaim}

    with {:ok, claim} <- TerritorialClaim.visible(claim_id, facts.region_id, facts.surface_revision),
         :ok <- permit(ClaimAccess.tier(user_id, claim)),
         {:ok, piece} <- SurfaceEquipment.container_piece(claim, cell, facts),
         {:ok, storage} <- storage(piece.container) do
      {:ok, claim, piece, storage}
    end
  end

  defp permit(tier) do
    if SpaceNova.World.ClaimAccess.may_use_storage?(tier),
      do: :ok,
      else: {:error, :container_not_permitted}
  end

  defp pack(user_id) do
    case Repo.get_by(Storage, user_id: user_id, kind: "personal", anchor_id: "personal") do
      nil -> {:error, :storage_unavailable}
      storage -> {:ok, storage}
    end
  end

  defp route("deposit", pack, crate), do: {pack, crate}
  defp route("withdraw", pack, crate), do: {crate, pack}

  defp view(piece, storage, claim) do
    with {:ok, held} <- SpaceNova.IndustrialInventory.contents(storage) do
      {:ok, %{claim_id: claim.id, container: piece.container, i: piece.i, j: piece.j,
              level: piece.level, name: piece.blueprint.name,
              mass_limit_g: storage.mass_limit_g, volume_limit_ml: storage.volume_limit_ml,
              entries: held.entries}}
    end
  end
end
