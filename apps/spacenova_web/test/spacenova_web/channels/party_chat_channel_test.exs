defmodule SpaceNovaWeb.PartyChatChannelTest do
  use ExUnit.Case, async: false
  import Phoenix.ChannelTest
  import SpaceNova.AccountsFixtures
  alias SpaceNovaWeb.{GameAuth, PartyChatChannel, UserSocket}
  @endpoint SpaceNovaWeb.Endpoint

  setup tags do
    SpaceNova.DataCase.setup_sandbox(tags)
    :ok
  end

  test "only authenticated pilots join; no arbitrary party topic" do
    helmet = socket(UserSocket, "helmet", %{socket_role: :helmet, helmet_player_id: 1})

    assert {:error, %{reason: "unauthorized"}} =
             subscribe_and_join(helmet, PartyChatChannel, "chat:party")

    account = verified_player_account_fixture()
    {:ok, pilot} = connect(UserSocket, %{"token" => GameAuth.socket_token(account)})

    assert {:ok, %{party: nil, invitation: nil}, channel} =
             subscribe_and_join(pilot, PartyChatChannel, "chat:party")

    assert_push "presence_state", %{}
    ref = push(channel, "send_message", %{"text" => "not a member", "party_id" => 999})
    assert_reply ref, :error, %{reason: "not_in_party"}
    refute_broadcast "party_message", %{}

    assert {:error, %{reason: "unauthorized"}} =
             subscribe_and_join(pilot, PartyChatChannel, "chat:party:999")
  end
end
