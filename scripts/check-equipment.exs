# Read-only local candidate check. No database or application start required.
case System.argv() do
  [root, key, revision] ->
    case SpaceNova.World.EquipmentAsset.load(root, key, revision) do
      {:ok, asset} ->
        IO.puts("Equipment candidate verified: #{asset.key}/#{asset.revision}")
        IO.puts("Source asset: #{asset.source_asset_id}")
        IO.puts("Model bytes: #{byte_size(asset.model_bytes)}")
        IO.puts("SHA-256: #{asset.manifest["glb_sha256"]}")
        IO.puts("Embedded base-colour texture referenced: #{asset.textured?}")
        IO.puts("Collision size (m): #{inspect(asset.manifest["collision"]["size_m"])}")
        IO.puts("Interaction: #{inspect(asset.manifest["interaction"])}")
        IO.puts("Candidate only — no world placement or publication.")

      {:error, reason} ->
        Mix.raise("Equipment candidate rejected: #{inspect(reason)}")
    end

  _ ->
    Mix.raise("Usage: MIX_ENV=test mix run --no-start scripts/check-equipment.exs assets ASSET_KEY REVISION")
end
