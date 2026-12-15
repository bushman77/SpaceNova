defmodule SpaceNovaWeb.GameContentController do
  @moduledoc """
  Explicit operator-installed content release, not a filesystem browser.
  Clients trust the selected server's TLS origin and verify immutable bytes.
  No candidate sources, credentials, collision indexes or arbitrary paths.
  """
  use SpaceNovaWeb, :controller
  alias Core.World.CompiledSurface

  @caps %{"world" => 268_435_456, "equipment" => 16_777_216}
  @schema "spacenova.content.v1"

  def manifest(conn, _params) do
    case catalog() do
      {:ok, _, manifest} ->
        conn
        |> put_resp_header("cache-control", "no-store")
        |> json(manifest)

      _ -> unavailable(conn)
    end
  end

  def asset(conn, %{"kind" => kind, "digest" => digest}) do
    with {:ok, root, manifest} <- catalog(),
         %{"bytes" => size} <- Enum.find(manifest["assets"], &(&1["kind"] == kind and &1["sha256"] == digest)),
         path <- Path.join([root, kind, digest]),
         {:ok, %{type: :regular, size: ^size}} <- File.lstat(path) do
      conn
      |> put_resp_header("cache-control", "public, max-age=31536000, immutable")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_content_type("application/octet-stream")
      |> send_file(200, path)
    else
      _ -> unavailable(conn)
    end
  end

  defp catalog do
    root = Application.get_env(:spacenova_web, :game_content_root)

    with true <- is_binary(root) and CompiledSurface.active?(),
         path <- Path.join(root, "manifest.json"),
         {:ok, %{type: :regular, size: n}} when n > 0 and n <= 65_536 <- File.lstat(path),
         {:ok, bytes} <- File.read(path),
         true <- byte_size(bytes) == n,
         {:ok, %{"schema" => @schema, "assets" => assets} = manifest} <- Jason.decode(bytes),
         true <- valid_assets?(root, assets),
         [%{"sha256" => world}] <- Enum.filter(assets, &(&1["kind"] == "world")),
         true <- CompiledSurface.id() == "eqg:" <> world,
         {:ok, %{instances: instances}} <- CompiledSurface.equipment_snapshot(CompiledSurface.id()),
         true <- Enum.all?(instances, fn row ->
           Enum.any?(assets, &(&1["kind"] == "equipment" and &1["sha256"] == row.model_sha256))
         end) do
      {:ok, root, %{"schema" => @schema, "assets" => assets}}
    else
      _ -> {:error, :content_unavailable}
    end
  end

  defp valid_assets?(root, assets) when is_list(assets) and length(assets) in 1..128 do
    Enum.all?(assets, fn
      %{"kind" => kind, "sha256" => sha, "bytes" => n} ->
        is_binary(sha) and Regex.match?(~r/\A[0-9a-f]{64}\z/, sha) and
          is_integer(n) and n > 0 and n <= Map.get(@caps, kind, 0) and
          match?({:ok, %{type: :regular, size: ^n}}, File.lstat(Path.join([root, kind, sha])))
      _ -> false
    end) and
      Enum.uniq_by(assets, &{&1["kind"], &1["sha256"]}) == assets and
      Enum.sum(Enum.map(assets, & &1["bytes"])) <= 2_147_483_648
  end

  defp valid_assets?(_, _), do: false

  defp unavailable(conn) do
    conn |> put_resp_header("cache-control", "no-store") |> send_resp(404, "Game content unavailable")
  end
end
