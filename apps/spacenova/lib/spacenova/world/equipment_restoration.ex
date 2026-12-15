defmodule SpaceNova.World.EquipmentRestoration do
  @moduledoc """
  Restore durable equipment collision before the authoritative map starts.
  No owner login or client asset is needed to make a persisted object solid.
  This is a startup snapshot, not a live mutation service.
  """
  import Ecto.Query
  alias Core.World.{CompiledSurface, EarthArrival, EquipmentCollision}
  alias SpaceNova.Repo
  alias SpaceNova.World.PlacedEquipment

  def start_world(opts) do
    with :ok <- restore() do
      Core.World.Supervisor.start_link(opts)
    end
  end

  def restore do
    case CompiledSurface.current() do
      nil -> :ok
      %{id: revision} ->
        region = EarthArrival.region_id()
        limit = EquipmentCollision.limit() + 1
        rows = Repo.all(from p in PlacedEquipment, where: p.region_id == ^region, limit: ^limit)

        with true <- length(rows) <= EquipmentCollision.limit(),
             {:ok, colliders} <- descriptors(rows, revision),
             :ok <- CompiledSurface.restore_equipment(revision, colliders) do
          :ok
        else
          {:error, _} = error -> error
          _ -> {:error, :equipment_collision_capacity}
        end
    end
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
