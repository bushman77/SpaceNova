defmodule SpaceNova.World.CompiledZone do
  @moduledoc """
  Load a local immutable zone candidate and verify its archive and collision
  digests before exposing collision queries. A candidate never grants access.
  This is not a published zone registry or a runtime admission hook.
  """
  alias Core.World.CompiledCollision

  def load(root, system, body, zone, revision)
      when is_binary(root) and is_binary(system) and is_binary(body) and
             is_binary(zone) and is_binary(revision) do
    if Enum.all?([system, body, zone], &valid_id?/1) and
         Regex.match?(~r/^[0-9]{4}$/, revision) and revision != "0000" do
      dir = Path.join([root, "systems", system, body, "zones", zone, "revisions", revision])

      with {:ok, json} <- read_regular(Path.join(dir, "manifest.json"), 32 * 1024),
           {:ok, manifest} <- Jason.decode(json),
           true <- valid_manifest?(manifest, system, body, zone, revision),
           {:ok, archive_digest, _} <-
             verify_file(dir, manifest["archive"], zone <> ".eqg", 256 * 1024 * 1024),
           {:ok, _collision_digest, collision} <-
             verify_file(dir, manifest["collision"], "collision.bin", 128 * 1024 * 1024),
           {:ok, index} <- CompiledCollision.decode(collision, archive_digest) do
        {:ok, %{manifest: manifest, collision: index}}
      else
        false -> {:error, :invalid_candidate_manifest}
        {:error, _} = error -> error
      end
    else
      {:error, :invalid_zone_address}
    end
  end

  def load(_, _, _, _, _), do: {:error, :invalid_zone_address}

  defp valid_id?(value), do: Regex.match?(~r/^[a-z][a-z0-9_]{0,31}$/, value)

  defp valid_manifest?(m, system, body, zone, revision) when is_map(m) do
    region = m["region_id"]
    prefix = system <> ":surface:" <> body <> ":"

    m["schema"] == "spacenova.zone_candidate.v1" and m["status"] == "candidate" and
      m["system"] == system and m["body"] == body and m["zone"] == zone and
      m["revision"] == revision and m["coordinates"] == "east_up_south_metres" and
      is_binary(region) and String.starts_with?(region, prefix) and
      Regex.match?(~r/^[a-z][a-z0-9_]{0,63}$/, String.replace_prefix(region, prefix, "")) and
      match?(%{"format" => "SNC1"}, m["collision"])
  end

  defp valid_manifest?(_, _, _, _, _), do: false

  defp read_regular(path, cap) do
    with {:ok, %{type: :regular, size: size}} when size > 0 and size <= cap <- File.lstat(path),
         {:ok, bytes} <- File.read(path),
         true <- byte_size(bytes) == size do
      {:ok, bytes}
    else
      _ -> {:error, {:invalid_file, path}}
    end
  end

  defp verify_file(dir, %{"file" => expected, "bytes" => size, "sha256" => sha}, expected, cap)
       when is_integer(size) and size > 0 and size <= cap and is_binary(sha) do
    with true <- Regex.match?(~r/^[0-9a-f]{64}$/, sha),
         {:ok, expected_digest} <- Base.decode16(sha, case: :lower),
         {:ok, raw} <- read_regular(Path.join(dir, expected), cap),
         true <- byte_size(raw) == size,
         true <- :crypto.hash(:sha256, raw) == expected_digest do
      {:ok, expected_digest, raw}
    else
      _ -> {:error, {:asset_integrity_failure, expected}}
    end
  end

  defp verify_file(_, _, _, _), do: {:error, :invalid_asset_descriptor}
end
