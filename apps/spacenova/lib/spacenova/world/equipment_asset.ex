defmodule SpaceNova.World.EquipmentAsset do
  @moduledoc """
  Read-only loader for local, uncommissioned equipment revisions. The game-owned
  asset key is separate from the source export ID. No ownership or placement
  authority is inferred from artwork metadata.
  """

  @manifest_limit 64 * 1024
  @model_limit 16 * 1024 * 1024
  @convention "metres; Y up; ground origin; front +Z"

  def load(root, key, revision)
      when is_binary(root) and is_binary(key) and is_binary(revision) do
    if valid_id?(key) and Regex.match?(~r/^[0-9]{4}$/, revision) and revision != "0000" do
      root = Path.expand(root)

      with {:ok, dir} <- candidate_directory(root, ["equipment", key, "revisions", revision]),
           {:ok, names} <- File.ls(dir),
           {:ok, filename} <- single_manifest(names),
           {:ok, json} <- read_regular(Path.join(dir, filename), @manifest_limit),
           {:ok, manifest} <- Jason.decode(json),
           true <- valid_manifest?(manifest, filename),
           {:ok, bytes} <- read_regular(Path.join(dir, manifest["model_file"]), @model_limit),
           true <- byte_size(bytes) == manifest["glb_bytes"],
           true <- sha256(bytes) == manifest["glb_sha256"],
           {:ok, document} <- glb_document(bytes) do
        {:ok,
         %{
           key: key,
           revision: revision,
           source_asset_id: manifest["asset_id"],
           manifest: manifest,
           manifest_sha256: sha256(json),
           model_bytes: bytes,
           textured?: base_color_texture?(document),
           status: :candidate
         }}
      else
        false -> {:error, :invalid_manifest_or_integrity_failure}
        {:error, _} = error -> error
      end
    else
      {:error, :invalid_equipment_address}
    end
  end

  def load(_, _, _), do: {:error, :invalid_equipment_address}

  defp valid_id?(value) when is_binary(value),
    do: Regex.match?(~r/^[a-z0-9][a-z0-9_-]{0,63}$/, value)

  defp valid_id?(_), do: false

  defp candidate_directory(root, segments) do
    Enum.reduce_while(segments, {:ok, root}, fn segment, {:ok, parent} ->
      path = Path.join(parent, segment)

      case File.lstat(path) do
        {:ok, %{type: :directory}} -> {:cont, {:ok, path}}
        _ -> {:halt, {:error, {:invalid_candidate_directory, path}}}
      end
    end)
  end

  defp single_manifest(names) do
    case Enum.filter(names, &String.ends_with?(&1, ".asset.json")) do
      [name] -> {:ok, name}
      _ -> {:error, :expected_one_asset_manifest}
    end
  end

  defp read_regular(path, cap) do
    with {:ok, %{type: :regular, size: size}} when size > 0 and size <= cap <- File.lstat(path),
         {:ok, bytes} <- File.open(path, [:read, :binary], fn io -> IO.binread(io, cap + 1) end),
         true <- is_binary(bytes) and byte_size(bytes) == size do
      {:ok, bytes}
    else
      _ -> {:error, {:invalid_asset_file, path}}
    end
  end

  defp sha256(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  defp digest?(value) when is_binary(value), do: Regex.match?(~r/^[0-9a-f]{64}$/, value)
  defp digest?(_), do: false

  defp valid_manifest?(m, filename) when is_map(m) do
    id = m["asset_id"]
    size = m["glb_bytes"]

    m["schema"] == "ai3d.asset_export.v1" and
      m["asset_kind"] == "industrial_equipment" and m["format"] == "glb" and
      valid_id?(id) and filename == id <> ".asset.json" and
      m["model_file"] == id <> ".glb" and
      valid_id?(m["equipment_type"]) and is_binary(m["name"]) and
      String.trim(m["name"]) != "" and String.length(m["name"]) <= 100 and
      m["coordinate_convention"] == @convention and
      m["world_placement_validated"] == false and digest?(m["glb_sha256"]) and
      digest?(m["design_sha256"]) and is_integer(size) and size >= 20 and
      size <= @model_limit and valid_geometry?(m["collision"], m["interaction"])
  end

  defp valid_manifest?(_, _), do: false

  defp valid_geometry?(
         %{"shape" => "box", "size_m" => [w, h, d], "center_m" => [cx, cy, cz]},
         %{"position_m" => [x, y, z], "radius_m" => radius}
       ) do
    Enum.all?([w, h, d], &(is_number(&1) and &1 >= 0.05 and &1 <= 30)) and
      Enum.all?([cx, cy, cz, x, y, z, radius], &is_number/1) and
      cx == 0 and cy == h / 2 and cz == 0 and
      abs(x) <= w / 2 and y >= 0 and y <= h and
      z >= d / 2 + 0.1 and z <= d / 2 + 5 and radius >= 0.25 and radius <= 5
  end

  defp valid_geometry?(_, _), do: false

  # Structural GLB checks only: the eventual renderer must independently
  # validate the decoded geometry, bounds and material resources.
  defp glb_document(
         <<"glTF", 2::little-32, total::little-32, len::little-32, "JSON", rest::binary>> =
           bytes
       )
       when total == byte_size(bytes) and len > 0 and rem(len, 4) == 0 and
              len <= byte_size(rest) do
    <<json::binary-size(len), tail::binary>> = rest

    with true <- valid_bin_chunk?(tail),
         {:ok, %{"asset" => %{"version" => "2.0"}, "meshes" => meshes} = doc} <-
           Jason.decode(json),
         true <- is_list(meshes) and meshes != [],
         true <- Enum.all?(meshes, &valid_mesh?/1),
         true <- Enum.all?(["buffers", "images"], &embedded_resources?(doc, &1)) do
      {:ok, doc}
    else
      _ -> {:error, :invalid_or_external_glb}
    end
  end

  defp glb_document(_), do: {:error, :invalid_or_external_glb}

  defp valid_bin_chunk?(<<>>), do: true

  defp valid_bin_chunk?(<<len::little-32, "BIN", 0, data::binary>>),
    do: len == byte_size(data) and rem(len, 4) == 0

  defp valid_bin_chunk?(_), do: false

  defp valid_mesh?(%{"primitives" => primitives}) when is_list(primitives) and primitives != [] do
    Enum.all?(primitives, fn
      %{"attributes" => %{"POSITION" => index}} when is_integer(index) and index >= 0 -> true
      _ -> false
    end)
  end

  defp valid_mesh?(_), do: false

  defp embedded_resources?(doc, key) do
    case Map.get(doc, key, []) do
      rows when is_list(rows) ->
        Enum.all?(rows, &(is_map(&1) and not Map.has_key?(&1, "uri")))

      _ ->
        false
    end
  end

  defp entry(doc, key, index) when is_integer(index) and index >= 0 do
    case doc[key] do
      entries when is_list(entries) -> Enum.at(entries, index)
      _ -> nil
    end
  end

  defp entry(_, _, _), do: nil

  defp base_color_texture?(doc) do
    Enum.any?(doc["meshes"], fn mesh ->
      Enum.any?(mesh["primitives"], fn primitive ->
        with %{"pbrMetallicRoughness" => %{"baseColorTexture" => info}} when is_map(info) <-
               entry(doc, "materials", primitive["material"]),
             %{"source" => source} <- entry(doc, "textures", info["index"]),
             %{"bufferView" => view} <- entry(doc, "images", source),
             %{} <- entry(doc, "bufferViews", view),
             uv when is_integer(uv) and uv >= 0 <- Map.get(info, "texCoord", 0),
             %{} <- entry(doc, "accessors", primitive["attributes"]["TEXCOORD_#{uv}"]) do
          true
        else
          _ -> false
        end
      end)
    end)
  end
end
