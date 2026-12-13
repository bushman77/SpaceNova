defmodule SpaceNovaWeb.TerrainStore do
  @moduledoc """
  One supervised, optional coarse Earth snapshot. All disk reads occur
  during startup. Requests return bounded batches from verified binaries.
  No hot reload, movement authority, or high-resolution cache.
  """
  use GenServer
  require Logger

  alias Core.World.TerrainPacks
  alias SpaceNovaWeb.TerrainPackLoader

  @max_tiles 8
  @faces ~w(px nx py ny pz nz)

  def start_link(opts) do
    GenServer.start_link(__MODULE__, Keyword.get(opts, :directory),
      name: Keyword.get(opts, :name, __MODULE__)
    )
  end

  def request(payload, server \\ __MODULE__) do
    GenServer.call(server, {:request, payload})
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  @impl true
  def init(nil), do: {:ok, nil}
  def init(""), do: {:ok, nil}

  def init(directory) when is_binary(directory) do
    case TerrainPackLoader.open(Path.expand(directory)) do
      {:ok, store} ->
        Logger.info("Loaded coarse Earth terrain: #{store.bytes} bytes, L#{store.max_level}")
        {:ok, store}

      {:error, reason} ->
        Logger.warning("Coarse Earth terrain disabled: #{inspect(reason)}")
        {:ok, nil}
    end
  end

  @impl true
  def handle_call({:request, payload}, _from, store) do
    {:reply, response(store, payload), store}
  end

  @doc false
  def response(nil, _), do: {:error, :terrain_unavailable}

  def response(%TerrainPacks{} = store, %{"op" => "info"}) do
    {:ok,
     %{
       body_id: "earth",
       revision: store.revision,
       datum: store.datum,
       max_level: store.max_level,
       side: 33,
       tile_bytes: 4356,
       encoding: "int32-le-decimetres",
       nodata: -2_147_483_648,
       max_tiles: @max_tiles
     }}
  end

  def response(%TerrainPacks{} = store, %{"op" => "tiles", "revision" => revision, "keys" => keys})
      when is_list(keys) do
    cond do
      revision != store.revision ->
        {:error, :terrain_revision_mismatch}

      length(keys) not in 1..@max_tiles ->
        {:error, :invalid_terrain_request}

      true ->
        with {:ok, canonical} <- parse_keys(keys),
             true <- length(Enum.uniq(canonical)) == length(canonical),
             {:ok, tiles} <- read_tiles(store, canonical) do
          {:ok, %{revision: store.revision, tiles: tiles}}
        else
          {:error, _} = error -> error
          _ -> {:error, :invalid_terrain_request}
        end
    end
  end

  def response(_, _), do: {:error, :invalid_terrain_request}

  defp parse_keys(keys) do
    Enum.reduce_while(keys, {:ok, []}, fn
      [face, level, i, j], {:ok, acc}
      when face in @faces and is_integer(level) and level in 0..5 and
             is_integer(i) and i >= 0 and is_integer(j) and j >= 0 ->
        size = Integer.pow(2, level)

        if i < size and j < size,
          do: {:cont, {:ok, [{"earth", face, level, i, j} | acc]}},
          else: {:halt, {:error, :invalid_terrain_request}}

      _, _ ->
        {:halt, {:error, :invalid_terrain_request}}
    end)
    |> case do
      {:ok, reversed} -> {:ok, Enum.reverse(reversed)}
      error -> error
    end
  end

  defp read_tiles(store, keys) do
    Enum.reduce_while(keys, {:ok, []}, fn {"earth", face, level, i, j} = key, {:ok, acc} ->
      case TerrainPacks.lookup(store, key) do
        {:ok, tile} ->
          result = %{key: [face, level, i, j], samples: Base.encode64(tile.samples)}
          {:cont, {:ok, [result | acc]}}

        {:error, _} = error ->
          {:halt, error}
      end
    end)
    |> case do
      {:ok, reversed} -> {:ok, Enum.reverse(reversed)}
      error -> error
    end
  end
end
