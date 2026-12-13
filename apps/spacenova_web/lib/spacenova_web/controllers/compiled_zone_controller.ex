defmodule SpaceNovaWeb.CompiledZoneController do
  @moduledoc """
  Public, immutable game-rendering archive for the commissioned Earth zone.
  Collision data, manifests and arbitrary filesystem paths are not exposed.
  """
  use SpaceNovaWeb, :controller

  alias Core.World.CompiledSurface

  def show(conn, %{"digest" => digest}) do
    root = Application.get_env(:spacenova, :compiled_surface_root)

    with true <- is_binary(root),
         true <- Regex.match?(~r/^[a-f0-9]{64}$/, digest),
         true <- CompiledSurface.active?() and CompiledSurface.id() == "eqg:" <> digest,
         path <- Path.join([root, "systems", "sol", "earth", "zones", "continental_gateway",
                            "revisions", "0001", "continental_gateway.eqg"]),
         {:ok, %{type: :regular, size: size}} when size > 0 and size <= 268_435_456 <-
           File.lstat(path) do
      conn
      |> put_resp_header("access-control-allow-origin", "*")
      |> put_resp_header("cache-control", "public, max-age=31536000, immutable")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_content_type("application/octet-stream")
      |> send_file(200, path)
    else
      _ -> conn |> put_resp_header("cache-control", "no-store") |> send_resp(404, "Zone unavailable")
    end
  end
end
