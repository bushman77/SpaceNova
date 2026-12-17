defmodule SpaceNova.World.CompiledZone do
  @moduledoc """
  Load a local immutable zone candidate and verify its archive and collision
  digests before exposing collision queries. A candidate never grants access.
  This is not a published zone registry or a runtime admission hook.
  """
  alias Core.World.CompiledCollision
  @gateway_tree_sha "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae"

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
           {:ok, enhanced} <- tree_profile(dir, zone, archive_digest, collision),
           {:ok, index} <- CompiledCollision.decode(enhanced, archive_digest),
           {:ok, index} <- attach_original(index, collision, enhanced, archive_digest),
           {:ok, habitats} <- resource_habitats(dir, archive_digest) do
        {:ok, %{manifest: manifest, collision: index, resource_habitats: habitats}}
      else
        false -> {:error, :invalid_candidate_manifest}
        {:error, _} = error -> error
      end
    else
      {:error, :invalid_zone_address}
    end
  end

  def load(_, _, _, _, _), do: {:error, :invalid_zone_address}

  # Keep the verified original only long enough to distinguish the added
  # octagonal trunk triangles from scenery when building the local index.
  defp attach_original(index, same, same, _), do: {:ok, index}
  defp attach_original(index, original, _, digest) do
    with {:ok, base} <- CompiledCollision.decode(original, digest) do
      {:ok, Map.put(index, :without_trees, base)}
    end
  end

  # The exact Gateway archive uses the same deterministic client-side trunk
  # derivation. Refuse commissioning with an old collision sidecar.
  defp tree_profile(dir, "continental_gateway", digest, original) do
    sha = Base.encode16(digest, case: :lower)
    if sha == @gateway_tree_sha do
      with {:ok, raw} <- read_regular(Path.join(dir,"collision-trees-v1.json"),32*1024),
           {:ok, %{"schema" => "spacenova.collision_profile.v1",
                    "profile" => "gateway-crossed-trunks-v1",
                    "archive_sha256" => ^sha, "tree_count" => count,
                    "collision" => %{"format" => "SNC1"} = descriptor}} when is_integer(count) and count in 1..10_000 <- Jason.decode(raw),
           {:ok, _, bytes} <- verify_file(dir,descriptor,"collision-trees-v1.bin",128*1024*1024) do
        {:ok, bytes}
      else
        _ -> {:error, :gateway_tree_collision_profile_missing_or_invalid}
      end
    else
      {:ok, original}
    end
  end
  defp tree_profile(_, _, _, original), do: {:ok, original}

  defp resource_habitats(dir, digest) do
    path = Path.join(dir,"resource-habitats-v1.json")
    case File.lstat(path) do
      {:error,:enoent} -> {:ok,%{}}
      {:ok,_} ->
        with {:ok,raw} <- read_regular(path,32*1024*1024),
             {:ok,doc} <- Jason.decode(raw),
             {:ok,grid} <- SpaceNova.World.ResourceHabitats.decode(doc,Base.encode16(digest,case: :lower)) do
          {:ok,grid}
        else
          _ -> {:error,:invalid_resource_habitats}
        end
      _ -> {:error,:invalid_resource_habitats}
    end
  end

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
