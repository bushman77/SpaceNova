defmodule SpaceNova.World.EquipmentRestoration do
  @moduledoc """
  Restore durable equipment collision before the authoritative map starts.
  No owner login or client asset is needed to make a persisted object solid.
  Also prepares complete snapshots for serialized local claim settlement.
  """
  import Ecto.Query
  alias Core.World.{CompiledSurface, EarthArrival, EquipmentCollision}
  alias SpaceNova.Repo
  alias SpaceNova.World.{PlacedEquipment, TerritorialClaim}

  def start_world(opts) do
    with :ok <- restore() do
      Core.World.Supervisor.start_link(opts)
    end
  end

  def restore do
    case CompiledSurface.current() do
      nil -> :ok
      %{id: revision} ->
        with {:ok, colliders} <- candidate(EarthArrival.region_id(), revision) do
          CompiledSurface.restore_equipment(revision, colliders)
        end
    end
  end

  @doc "Load both legacy assets and starter claim consoles as one collision snapshot."
  def candidate(region, revision) do
    limit = EquipmentCollision.limit() + 1
    rows = Repo.all(from p in PlacedEquipment, where: p.region_id == ^region, limit: ^limit)
    claims = TerritorialClaim.rows(region)
    with true <- length(rows) + length(claims) <= EquipmentCollision.limit(),
         {:ok, legacy} <- descriptors(rows, revision),
         {:ok, consoles} <- claim_descriptors(claims, revision, legacy) do
      {:ok, legacy ++ consoles}
    else
      {:error, _} = error -> error
      _ -> {:error, :equipment_collision_capacity}
    end
  end

  defp claim_descriptors(rows, revision, legacy) do
    alias Core.World.Territory
    Enum.reduce_while(rows, {:ok, []}, fn row, {:ok, acc} ->
      with {:ok, console} <- TerritorialClaim.descriptor(row, revision),
           true <- Territory.claimable?(console.territory,
             Enum.map(acc, & &1.territory) ++ Enum.map(legacy, & &1.bounds)) do
        {:cont, {:ok, [console | acc]}}
      else
        {:error, _} = error -> {:halt, error}
        _ -> {:halt, {:error, :overlapping_persisted_claims}}
      end
    end)
  end

  defp descriptors(rows, revision) do
    Enum.reduce_while(rows, {:ok, []}, fn row, {:ok, acc} ->
      case descriptor(row, revision) do
        {:ok, value} -> {:cont, {:ok, [value | acc]}}
        error -> {:halt, error}
      end
    end)
  end

  defp descriptor(%PlacedEquipment{surface_revision: revision, bounds: bounds} = row, revision)
       when is_map(bounds) do
    b = %{
      min_x: bounds["min_x"], max_x: bounds["max_x"],
      min_z: bounds["min_z"], max_z: bounds["max_z"]
    }

    if EquipmentCollision.valid_bounds?(b) and is_number(row.x) and is_number(row.z) and
         is_number(row.y) and abs(row.y) <= 0.2 and is_number(row.yaw) and abs(row.yaw) <= :math.pi() and
         abs((b.min_x + b.max_x) / 2 - row.x) <= 1.0e-6 and
         abs((b.min_z + b.max_z) / 2 - row.z) <= 1.0e-6 and
         digest?(row.model_sha256) and digest?(row.manifest_sha256) do
      {:ok, %{
        id: row.id, bounds: b,
        x: row.x, y: row.y, z: row.z, yaw: row.yaw,
        asset_key: row.asset_key, asset_revision: row.asset_revision,
        model_sha256: row.model_sha256, manifest_sha256: row.manifest_sha256
      }}
    else
      {:error, {:invalid_persisted_equipment, row.id}}
    end
  end

  defp descriptor(row, _revision), do: {:error, {:equipment_surface_revision_mismatch, row.id}}

  defp digest?(value) when is_binary(value), do: Regex.match?(~r/^[0-9a-f]{64}$/, value)
  defp digest?(_), do: false
end
