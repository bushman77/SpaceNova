defmodule SpaceNovaWeb.GameContentControllerTest do
  use SpaceNovaWeb.ConnCase, async: false
  alias Core.World.CompiledSurface

  test "explicit content root serves only catalog assets for active world", %{conn: conn} do
    root = Path.join(System.tmp_dir!(), "content-#{System.unique_integer([:positive])}")
    old_root = Application.get_env(:spacenova_web, :game_content_root)
    old_surface = CompiledSurface.current()
    bytes = "fixture archive"
    sha = Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
    File.mkdir_p!(Path.join(root, "world"))
    File.write!(Path.join([root, "world", sha]), bytes)
    manifest = %{"schema" => "spacenova.content.v1", "assets" => [%{"kind" => "world", "sha256" => sha, "bytes" => byte_size(bytes)}]}
    File.write!(Path.join(root, "manifest.json"), Jason.encode!(manifest))
    Application.put_env(:spacenova_web, :game_content_root, root)
    :persistent_term.put({CompiledSurface, :active}, %{id: "eqg:" <> sha, equipment_instances: [], recovering: %{}})
    on_exit(fn ->
      Application.put_env(:spacenova_web, :game_content_root, old_root)
      if old_surface, do: :persistent_term.put({CompiledSurface, :active}, old_surface), else: CompiledSurface.clear()
      File.rm_rf!(root)
    end)
    assert json_response(get(conn, "/game-content/v1/manifest.json"), 200) == manifest
    assert response(get(recycle(conn), "/game-content/v1/world/#{sha}"), 200) == bytes
    assert response(get(recycle(conn), "/game-content/v1/equipment/#{sha}"), 404)
    CompiledSurface.clear()
    assert response(get(recycle(conn), "/game-content/v1/manifest.json"), 404)
  end
end
