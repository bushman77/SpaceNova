defmodule SpaceNovaWeb.TerrainPackLoader do
  @moduledoc """
  Explicit setup-time bridge from the existing Jason dependency to Core's
  immutable coarse terrain snapshot. No automatic boot or gameplay wiring.
  """

  alias Core.World.TerrainPacks

  @manifest_limit 64 * 1024

  def open(directory) when is_binary(directory) do
    path = Path.join(directory, "manifest.json")

    with {:ok, %{type: :regular, size: size}} when size <= @manifest_limit <- File.stat(path),
         {:ok, data} <- File.open(path, [:read, :binary], &IO.binread(&1, @manifest_limit + 1)),
         true <- is_binary(data) and byte_size(data) <= @manifest_limit,
         {:ok, manifest} <- Jason.decode(data) do
      TerrainPacks.load(directory, manifest)
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :invalid_manifest}
    end
  end
end
