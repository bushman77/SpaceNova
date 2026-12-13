defmodule SpaceNovaWeb.RegistrationEmailTest do
  use ExUnit.Case, async: true

  alias SpaceNovaWeb.RegistrationEmail

  test "resend follows the verification origin without leaking its token" do
    account = %{email: "pilot@example.test", pilot_name: "Pilot"}

    for origin <- ["https://spacenova.info", "https://custom.example.test:4000"] do
      email = RegistrationEmail.verification(account, origin <> "/verify-account?token=secret")

      assert email.text_body =~ origin <> "/register/resend"
      refute email.text_body =~ "/register/resend?token="
    end
  end
end
