defmodule SpaceNovaWeb.CompiledZoneControllerTest do
  use SpaceNovaWeb.ConnCase, async: false

  alias Core.World.CompiledSurface

  setup do
    root = Path.join(System.tmp_dir!(), "spacenova-zone-test-#{System.unique_integer([:positive])}")
    dir = Path.join([root, "systems", "sol", "earth", "zones", "continental_gateway", "revisions", "0001"])
    File.mkdir_p!(dir)
    bytes = "fixture archive"
    digest = Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
    File.write!(Path.join(dir, "continental_gateway.eqg"), bytes)

    prior_root = Application.get_env(:spacenova, :compiled_surface_root)
    prior_surface = CompiledSurface.current()
    Application.put_env(:spacenova, :compiled_surface_root, root)
    :persistent_term.put({CompiledSurface, :active}, %{id: "eqg:" <> digest})

    on_exit(fn ->
      if prior_surface, do: :persistent_term.put({CompiledSurface, :active}, prior_surface), else: CompiledSurface.clear()
      if prior_root, do: Application.put_env(:spacenova, :compiled_surface_root, prior_root),
        else: Application.delete_env(:spacenova, :compiled_surface_root)
      File.rm_rf!(root)
    end)

    %{digest: digest, bytes: bytes}
  end

  test "the exact commissioned archive is publicly cacheable without credentials", %{conn: conn, digest: digest, bytes: bytes} do
    conn = get(conn, "/zone-assets/#{digest}/continental_gateway.eqg")
    assert response(conn, 200) == bytes
    assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
    assert get_resp_header(conn, "cache-control") == ["public, max-age=31536000, immutable"]
  end

  test "wrong or inactive digest cannot retrieve the archive", %{conn: conn, digest: digest} do
    assert response(get(conn, "/zone-assets/#{String.duplicate("0", 64)}/continental_gateway.eqg"), 404)
    CompiledSurface.clear()
    assert response(get(recycle(conn), "/zone-assets/#{digest}/continental_gateway.eqg"), 404)
  end
end
