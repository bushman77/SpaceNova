defmodule SpaceNova.IndustrialInventory do
  @moduledoc """
  Transactional storage for industrial items. Internal server API only.
  No channel calls it. Provisioning nonpersonal storage, source authorization
  and physical access must be validated by their owning gameplay contexts
  before exposing these operations. Legacy ship inventory is untouched.
  """

  import Ecto.Query
  alias Core.Inventory.{Catalog, Container, Entry}
  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.IndustrialInventory.{Grant, Stack, Storage}
  alias SpaceNova.Repo

  @kinds ~w(personal vehicle base industrial)

  def provision(user_id, kind, anchor, mass, volume)
      when is_integer(user_id) and user_id > 0 and kind in @kinds and is_binary(anchor) and
             is_integer(mass) and mass >= 0 and is_integer(volume) and volume >= 0 do
    if String.trim(anchor) == "" or (kind == "personal" and anchor != "personal") do
      {:error, :invalid_storage}
    else
      Repo.transaction(fn ->
        lock_account!(user_id)

        existing = Repo.get_by(Storage, user_id: user_id, kind: kind, anchor_id: anchor)

        case existing do
          nil ->
            Repo.insert!(%Storage{
              user_id: user_id,
              kind: kind,
              anchor_id: anchor,
              mass_limit_g: mass,
              volume_limit_ml: volume
            })

          %Storage{} = storage ->
            if storage.mass_limit_g == mass and storage.volume_limit_ml == volume,
              do: storage,
              else: Repo.rollback(:capacity_mismatch)
        end
      end)
    end
  end

  def provision(_, _, _, _, _), do: {:error, :invalid_storage}

  def snapshot(user_id, inventory_id) do
    case Repo.get_by(Storage, id: inventory_id, user_id: user_id) do
      nil -> {:error, :storage_unavailable}
      storage -> {:ok, load(storage)}
    end
  end

  @doc "Grant a stack exactly once for an authoritative source key."
  def grant(user_id, inventory_id, item_id, quantity, source_key, opts \\ [])

  def grant(user_id, inventory_id, item_id, quantity, source_key, opts)
      when is_integer(user_id) and user_id > 0 and is_integer(inventory_id) and
             is_binary(item_id) and is_integer(quantity) and quantity > 0 and
             is_binary(source_key) and byte_size(source_key) > 0 do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = lock_storage!(user_id, inventory_id)

      case Repo.get_by(Grant, user_id: user_id, source_key: source_key) do
        %Grant{item_id: ^item_id, quantity: ^quantity} = receipt ->
          {:already_granted, receipt.entry_id}

        %Grant{} ->
          Repo.rollback(:source_key_conflict)

        nil ->
          entry = %Entry{id: Ecto.UUID.generate(), item_id: item_id, quantity: quantity}
          before = load(storage)
          after_grant = unwrap!(Container.add(before, entry, catalog))
          persist!(storage, before, after_grant)

          Repo.insert!(%Grant{
            user_id: user_id,
            source_key: source_key,
            entry_id: entry.id,
            item_id: item_id,
            quantity: quantity
          })

          {:granted, entry.id}
      end
    end)
  end

  def grant(_, _, _, _, _, _), do: {:error, :invalid_grant}

  @doc "Move items between storage owned by the same pilot."
  def transfer(user_id, from_id, to_id, entry_id, quantity, opts \\ [])

  def transfer(user_id, from_id, to_id, entry_id, quantity, opts)
      when is_integer(user_id) and user_id > 0 and is_integer(from_id) and
             is_integer(to_id) and from_id != to_id and is_binary(entry_id) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)

      rows =
        [from_id, to_id]
        |> Enum.sort()
        |> Map.new(fn id -> {id, lock_storage!(user_id, id)} end)

      source = load(rows[from_id])
      destination = load(rows[to_id])

      case Container.transfer(source, destination, entry_id, quantity, Ecto.UUID.generate(), catalog) do
        {:ok, next_source, next_destination} ->
          # Remove the original before inserting a whole-stack move with the
          # same instance ID. Both operations are covered by the transaction.
          persist!(rows[from_id], source, next_source)
          persist!(rows[to_id], destination, next_destination)
          :transferred

        {:error, reason} ->
          Repo.rollback(reason)
      end
    end)
  end

  def transfer(_, _, _, _, _, _), do: {:error, :invalid_transfer}

  def equip(user_id, inventory_id, entry_id, opts \\ []),
    do: change_slot(user_id, inventory_id, entry_id, :equip, opts)

  def unequip(user_id, inventory_id, entry_id, opts \\ []),
    do: change_slot(user_id, inventory_id, entry_id, :unequip, opts)

  defp change_slot(user_id, inventory_id, entry_id, action, opts) do
    catalog = Keyword.get(opts, :catalog, Catalog.all())

    Repo.transaction(fn ->
      lock_account!(user_id)
      storage = lock_storage!(user_id, inventory_id)
      if storage.kind != "personal", do: Repo.rollback(:not_personal_inventory)
      before = load(storage)

      updated =
        case action do
          :equip -> unwrap!(Container.equip(before, entry_id, catalog))
          :unequip -> unwrap!(Container.unequip(before, entry_id, catalog))
        end

      persist!(storage, before, updated)
      updated
    end)
  end

  defp lock_account!(user_id) do
    case Repo.one(from a in PlayerAccount, where: a.id == ^user_id, lock: "FOR UPDATE") do
      nil -> Repo.rollback(:account_unavailable)
      account -> account
    end
  end

  defp lock_storage!(user_id, id) do
    query =
      from s in Storage,
        where: s.user_id == ^user_id and s.id == ^id,
        lock: "FOR UPDATE"

    case Repo.one(query) do
      nil -> Repo.rollback(:storage_unavailable)
      storage -> storage
    end
  end

  defp load(storage) do
    entries =
      Repo.all(from s in Stack, where: s.inventory_id == ^storage.id, order_by: s.id)
      |> Enum.map(fn s ->
        %Entry{
          id: s.id,
          item_id: s.item_id,
          quantity: s.quantity,
          slot: s.slot,
          condition: s.condition
        }
      end)

    %Container{
      mass_limit_g: storage.mass_limit_g,
      volume_limit_ml: storage.volume_limit_ml,
      entries: entries
    }
  end

  defp persist!(storage, before, updated) do
    old = Map.new(before.entries, &{&1.id, &1})
    new = Map.new(updated.entries, &{&1.id, &1})

    removed = Map.keys(old) -- Map.keys(new)

    if removed != [] do
      Repo.delete_all(from s in Stack, where: s.inventory_id == ^storage.id and s.id in ^removed)
    end

    Enum.each(new, fn {id, entry} ->
      attrs = %{quantity: entry.quantity, slot: entry.slot, condition: entry.condition}

      case Map.get(old, id) do
        nil ->
          Repo.insert!(struct!(%Stack{id: id, inventory_id: storage.id, item_id: entry.item_id}, attrs))

        ^entry ->
          :ok

        _previous ->
          Repo.get!(Stack, id) |> Ecto.Changeset.change(attrs) |> Repo.update!()
      end
    end)
  end

  defp unwrap!({:ok, result}), do: result
  defp unwrap!({:error, reason}), do: Repo.rollback(reason)
end
