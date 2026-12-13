defmodule SpaceNovaWeb.PilotPresence do
  @moduledoc "Online communications directory; public pilot names only."
  use Phoenix.Presence,
    otp_app: :spacenova_web,
    pubsub_server: SpaceNova.PubSub
end
