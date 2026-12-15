defmodule SpaceNova.Accounts do
  @moduledoc """
  Account registration, authentication, and server-owned account lifecycle.

  Registration provisions the complete starter state in one database
  transaction. Player-controlled input is restricted to identity credentials.
  """

  import Ecto.Query, warn: false

  alias SpaceNova.Accounts.PlayerAccount
  alias SpaceNova.Accounts.PasswordReset
  alias SpaceNova.Accounts.Verification
  alias SpaceNova.Fleet
  alias SpaceNova.Inventory
  alias SpaceNova.Preferences
  alias SpaceNova.Repo
  alias SpaceNova.Titles
  alias Ecto.Multi

  @legacy_test_earth_sector Application.compile_env(:spacenova, :legacy_test_earth_sector, false)

  def list_player_accounts, do: Repo.all(PlayerAccount)

  def get_player_account!(id), do: Repo.get!(PlayerAccount, id)

  def get_by_username(username) when is_binary(username) do
    Repo.get_by(PlayerAccount, username: username)
  end

  @doc "Find an exact, verified public pilot name; never resolve by email or login name."
  def get_chat_pilot(name) when is_binary(name) and byte_size(name) <= 80 do
    case Repo.get_by(PlayerAccount, pilot_name: name) do
      %PlayerAccount{verification: %{"verified" => true}} = account -> account
      _ -> nil
    end
  end

  def get_chat_pilot(_), do: nil

  def chat_ignored_ids(id) do
    case Repo.get(PlayerAccount, id) do
      %PlayerAccount{} = account -> ignored_ids(account)
      nil -> []
    end
  end

  def set_chat_ignored(id, other_id, ignored)
      when is_integer(id) and is_integer(other_id) and id != other_id and is_boolean(ignored) do
    Repo.transaction(fn ->
      case lock_account(id) do
        nil ->
          Repo.rollback(:account_not_found)

        account ->
          ids = ignored_ids(account)
          next = if ignored, do: Enum.uniq([other_id | ids]), else: List.delete(ids, other_id)

          if length(next) > 100 do
            Repo.rollback(:ignore_limit)
          else
            account
            |> PlayerAccount.system_changeset(%{
              "data" => Map.put(account.data || %{}, "chat_ignored_ids", next)
            })
            |> Repo.update()
            |> case do
              {:ok, _} -> next
              {:error, _} -> Repo.rollback(:ignore_update_failed)
            end
          end
      end
    end)
  end

  defp ignored_ids(account) do
    case Map.get(account.data || %{}, "chat_ignored_ids", []) do
      ids when is_list(ids) -> Enum.filter(ids, &is_integer/1)
      _ -> []
    end
  end

  def get_by_session_id(session_id) when is_binary(session_id) do
    Repo.get_by(PlayerAccount, session_id: session_id)
  end

  def get_player_accounts(ids) when is_list(ids) do
    ids = Enum.uniq(ids)

    from(account in PlayerAccount,
      where: account.id in ^ids,
      order_by: [asc: account.id]
    )
    |> Repo.all()
  end

  @doc """
  Registers an account and atomically provisions its inventory, settings,
  titles, starter ship, and both starter loadouts.
  """
  def register_account(attrs) when is_map(attrs) do
    {verification, token} = Verification.issue()

    account = %PlayerAccount{
      session_id: random_token(32),
      verification: verification
    }

    Multi.new()
    |> Multi.insert(:player_account, PlayerAccount.registration_changeset(account, attrs))
    |> Multi.run(:player_ships, fn _repo, %{player_account: player_account} ->
      Fleet.create_starter_ships_for_account(player_account.id)
    end)
    |> Multi.run(:player_equipment, fn _repo, %{player_account: player_account} ->
      Inventory.create_default_equipment_for_account(player_account.id)
    end)
    |> Multi.run(:player_settings, fn _repo, %{player_account: player_account} ->
      Preferences.create_default_settings_for_account(player_account.id)
    end)
    |> Multi.run(:player_titles, fn _repo, %{player_account: player_account} ->
      Titles.create_default_titles_for_account(player_account.id)
    end)
    |> Multi.run(:initial_location, fn _repo, %{player_account: account, player_ships: ship} ->
      if @legacy_test_earth_sector do
        {:ok, :legacy_test_sector}
      else
        SpaceNova.PilotLocation.provision_earth_start(account.id, ship.id)
      end
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{player_account: player_account}} ->
        {:ok, %{player_account | password: nil, verification_token: token}}

      {:error, :player_account, changeset, _changes_so_far} ->
        {:error, changeset}

      {:error, step, reason, _changes_so_far} ->
        {:error, {:provisioning_failed, step, reason}}
    end
  end

  def authenticate_by_username_and_password(username, password)
      when is_binary(username) and is_binary(password) do
    case get_by_username(username) do
      %PlayerAccount{} = account ->
        cond do
          not Bcrypt.verify_pass(password, account.password_hash) ->
            {:error, :invalid_credentials}

          get_in(account.verification, ["verified"]) != true ->
            {:error, :unverified}

          true ->
            {:ok, account}
        end

      nil ->
        Bcrypt.no_user_verify()
        {:error, :invalid_credentials}
    end
  end

  @doc """
  Rotates an unverified account's verification token under a row lock.

  Resends are throttled per account. Unknown, verified or throttled addresses
  return {:ok, :ignored} so the HTTP layer does not reveal account existence.
  A successful result contains a transient token for one email delivery.
  """
  def request_verification_email(email) when is_binary(email) do
    normalized_email = email |> String.trim() |> String.downcase()

    Repo.transaction(fn ->
      account =
        from(player in PlayerAccount,
          where: player.email == ^normalized_email,
          lock: "FOR UPDATE"
        )
        |> Repo.one()

      now = System.system_time(:second)

      if account && Verification.resend_allowed?(account.verification || %{}, now) do
        {verification, token} = Verification.issue(account.verification || %{}, now)
        verification = Verification.mark_resend(verification, now)

        account
        |> PlayerAccount.system_changeset(%{"verification" => verification})
        |> Repo.update()
        |> case do
          {:ok, updated} -> %{updated | verification_token: token}
          {:error, _changeset} -> Repo.rollback(:verification_update_failed)
        end
      else
        :ignored
      end
    end)
  end

  def request_verification_email(_email), do: {:ok, :ignored}

  def verify_account(user_id, token) when is_integer(user_id) and is_binary(token) do
    Repo.transaction(fn ->
      case lock_account(user_id) do
        %PlayerAccount{} = account -> verify_locked_account(account, token)
        nil -> Repo.rollback(:not_found)
      end
    end)
  end

  def login_account(username, password)
      when is_binary(username) and is_binary(password) do
    # Serialize login with password reset: a stale password must not create
    # a fresh session after a concurrent reset has committed.
    Repo.transaction(fn ->
      account =
        from(player in PlayerAccount, where: player.username == ^username, lock: "FOR UPDATE")
        |> Repo.one()

      cond do
        is_nil(account) ->
          Bcrypt.no_user_verify()
          Repo.rollback(:invalid_credentials)

        not Bcrypt.verify_pass(password, account.password_hash) ->
          Repo.rollback(:invalid_credentials)

        account.verification["verified"] != true ->
          Repo.rollback(:unverified)

        true ->
          account
          |> PlayerAccount.system_changeset(%{"session_id" => random_token(32)})
          |> Repo.update()
          |> case do
            {:ok, updated} -> updated
            {:error, changeset} -> Repo.rollback(changeset)
          end
      end
    end)
  end

  @doc "Issue recovery only to a verified account's existing email address."
  def request_password_reset(email) when is_binary(email) and byte_size(email) <= 260 do
    normalized = email |> String.trim() |> String.downcase()

    Repo.transaction(fn ->
      account =
        from(player in PlayerAccount, where: player.email == ^normalized, lock: "FOR UPDATE")
        |> Repo.one()

      now = System.system_time(:second)

      if account && account.verification["verified"] == true &&
           PasswordReset.allowed?(account.password_reset, now) do
        {record, token} = PasswordReset.issue(account.password_reset, now)

        case account |> Ecto.Changeset.change(password_reset: record) |> Repo.update() do
          {:ok, updated} -> {updated, token}
          {:error, _} -> Repo.rollback(:reset_update_failed)
        end
      else
        :ignored
      end
    end)
  end

  def request_password_reset(_), do: {:ok, :ignored}

  @doc "Consume recovery atomically, replace only password and login session."
  def reset_password(user_id, token, password, confirmation)
      when is_integer(user_id) and is_binary(token) and is_binary(password) and
             is_binary(confirmation) and byte_size(password) <= 72 and
             byte_size(confirmation) <= 72 do
    Repo.transaction(fn ->
      case lock_account(user_id) do
        %PlayerAccount{verification: %{"verified" => true}} = account ->
          if PasswordReset.valid?(account.password_reset, token, System.system_time(:second)) do
            account
            |> PlayerAccount.reset_password_changeset(
              password,
              confirmation,
              random_token(32),
              PasswordReset.consume(account.password_reset)
            )
            |> Repo.update()
            |> case do
              {:ok, updated} -> %{updated | password: nil}
              {:error, _} -> Repo.rollback(:invalid_password)
            end
          else
            Repo.rollback(:invalid_or_expired_token)
          end

        _ ->
          Repo.rollback(:invalid_or_expired_token)
      end
    end)
  end

  def reset_password(_, _, _, _), do: {:error, :invalid_password}

  def logout_account(user_id, session_id)
      when is_integer(user_id) and is_binary(session_id) do
    case Repo.get_by(PlayerAccount, id: user_id, session_id: session_id) do
      %PlayerAccount{} = account ->
        account
        |> PlayerAccount.system_changeset(%{"session_id" => random_token(32)})
        |> Repo.update()

      nil ->
        {:error, :invalid_session}
    end
  end

  @doc "Server-owned, account-persistent active ship configuration."
  def activate_configuration(user_id, configuration)
      when is_integer(user_id) and user_id > 0 and configuration in [1, 2] do
    Repo.transaction(fn ->
      case lock_account(user_id) do
        nil ->
          Repo.rollback(:account_not_found)

        %PlayerAccount{} = account ->
          account
          |> PlayerAccount.system_changeset(%{
            "data" => Map.put(account.data || %{}, "active_configuration", configuration)
          })
          |> Repo.update()
          |> case do
            {:ok, updated} -> updated
            {:error, reason} -> Repo.rollback(reason)
          end
      end
    end)
  end

  def activate_configuration(_user_id, _configuration),
    do: {:error, :invalid_configuration}

  def select_company(user_id, company) when is_integer(user_id) and is_binary(company) do
    faction_id = Map.get(%{"mmo" => 1, "eic" => 2, "vru" => 3}, company)

    if is_nil(faction_id) do
      {:error, :invalid_company}
    else
      Repo.transaction(fn ->
        case lock_account(user_id) do
          nil ->
            Repo.rollback(:not_found)

          %PlayerAccount{faction_id: current_faction} when current_faction in [1, 2, 3] ->
            Repo.rollback(:already_selected)

          %PlayerAccount{} = account ->
            account
            |> PlayerAccount.system_changeset(%{"faction_id" => faction_id})
            |> Repo.update()
            |> case do
              {:ok, updated_account} -> updated_account
              {:error, changeset} -> Repo.rollback(changeset)
            end
        end
      end)
    end
  end

  defp verify_locked_account(account, token) do
    verification = account.verification || %{}

    cond do
      verification["verified"] == true ->
        Repo.rollback(:already_verified)

      not Verification.valid?(verification, token) ->
        Repo.rollback(:invalid_or_expired_token)

      true ->
        account
        |> PlayerAccount.system_changeset(%{
          "verification" => Verification.verified(verification)
        })
        |> Repo.update()
        |> case do
          {:ok, verified_account} -> verified_account
          {:error, changeset} -> Repo.rollback(changeset)
        end
    end
  end

  defp lock_account(user_id) do
    from(account in PlayerAccount, where: account.id == ^user_id, lock: "FOR UPDATE")
    |> Repo.one()
  end

  defp random_token(bytes) do
    bytes
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
