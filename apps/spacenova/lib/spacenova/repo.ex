defmodule SpaceNova.Repo do
  use Ecto.Repo,
    otp_app: :spacenova,
    adapter: Ecto.Adapters.Postgres
end
