defmodule SpaceNova.World.TerritorialClaim do
  use Ecto.Schema
  import Ecto.Query
  alias Core.World.{ClaimFoundation, CompiledSurface, EquipmentCollision, EquipmentPlacement, Territory}
  alias SpaceNova.Repo

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  schema "territorial_claims" do
    field :user_id, :integer
    field :source_entry_id, Ecto.UUID
    field :request_key, :string
    field :region_id, :string
    field :surface_revision, :string
    field :x, :float
    field :y, :float
    field :z, :float
    field :yaw, :float
    field :foundation_top_y, :float
    field :foundation_request_key, :string
    field :grid_radius, :integer, default: Territory.grid_radius()
    field :pieces, :map, default: %{}
    field :foundation_tiles, :map, default: %{}
    timestamps(type: :utc_datetime_usec)
  end

  def rows(region) do
    limit = EquipmentCollision.limit() + 1
    Repo.all(from c in __MODULE__, where: c.region_id == ^region, limit: ^limit)
  end

  def descriptor(%__MODULE__{surface_revision: revision} = row, revision) do
    territory = Territory.bounds(row)
    # The built-in console is conservatively enclosed by its rotated box.
    extent = 0.4 * (abs(:math.cos(row.yaw)) + abs(:math.sin(row.yaw)))
    bounds = %{min_x: row.x - extent, max_x: row.x + extent,
      min_z: row.z - extent, max_z: row.z + extent}
    foundation = if is_number(row.foundation_top_y),
      do: ClaimFoundation.descriptor(row.x, row.z, row.foundation_top_y), else: nil
    with true <- is_number(row.y) and abs(row.yaw) <= :math.pi() and Territory.claimable?(territory, []),
         true <- (is_nil(foundation) and is_nil(row.foundation_request_key)) or
           (is_binary(row.foundation_request_key) and ClaimFoundation.valid?(foundation, row.x, row.y, row.z)),
         {:ok, tiles} <- ClaimFoundation.extensions(row),
         {:ok, pieces} <- Core.World.ClaimPiece.restore(row) do
      {:ok, %{id: row.id, kind: "territorial_claim", x: row.x, y: row.y, z: row.z,
        yaw: row.yaw, bounds: bounds, grid_radius: row.grid_radius, territory: territory, height_m: 1.2, foundation: foundation,
        foundation_tiles: tiles, pieces: pieces}}
    else
      _ -> {:error, {:invalid_territorial_claim, row.id}}
    end
  end
  def descriptor(row, _), do: {:error, {:claim_surface_revision_mismatch, row.id}}

  def candidate(facts, proposal, claims, equipment) do
    with true <- SpaceNova.World.SurfaceGathering.crafting_available?(facts),
         false <- Enum.any?(claims, &(&1.user_id == facts.user_id)),
         true <- Enum.all?(claims, &(&1.surface_revision == facts.surface_revision)),
         {:ok, terrain} <- CompiledSurface.equipment_candidate(facts.surface_revision, :clearing),
         {:ok, pose} <- EquipmentPlacement.validate(Territory.manifest(), proposal, facts.pilot,
           Enum.map(equipment, & &1.bounds) ++ facts.occupied_bounds, Map.put(terrain, :relief, Territory.console_relief())),
         plot = Territory.bounds(pose.x, pose.z),
         true <- Territory.claimable?(plot, Enum.map(claims, &Territory.bounds/1) ++
           Enum.map(equipment, & &1.bounds)),
         true <- Territory.supported?(plot, terrain.ground) do
      {:ok, pose}
    else
      {:error, _} = error -> error
      _ -> {:error, :territory_unavailable}
    end
  end

  def owned(user_id, region, revision) do
    case Repo.get_by(__MODULE__, user_id: user_id, region_id: region) do
      %__MODULE__{surface_revision: ^revision} = row -> {:ok, row}
      _ -> {:error, :territorial_claim_required}
    end
  end

  @doc """
  A claim by id on the live surface, whatever its owner.

  Standing is decided by `SpaceNova.World.ClaimAccess`, not by the lookup, so
  admitting associates and guild members later changes that module alone.
  """
  def visible(claim_id, region, revision) when is_binary(claim_id) do
    case Ecto.UUID.cast(claim_id) do
      {:ok, id} ->
        case Repo.get_by(__MODULE__, id: id, region_id: region) do
          %__MODULE__{surface_revision: ^revision} = row -> {:ok, row}
          _ -> {:error, :territorial_claim_required}
        end

      :error ->
        {:error, :territorial_claim_required}
    end
  end

  def visible(_, _, _), do: {:error, :territorial_claim_required}

  def owned_bounds(user_id, region, revision) do
    with {:ok, row} <- owned(user_id, region, revision), do: {:ok, Territory.bounds(row)}
  end

  def snapshot(facts) do
    CompiledSurface.regrow(facts)
    with {:ok, snapshot} <- CompiledSurface.equipment_snapshot(facts.surface_revision) do
      own = Repo.get_by(__MODULE__, user_id: facts.user_id, region_id: facts.region_id)
      instances = Enum.map(snapshot.instances, fn row ->
        if row[:kind] == "territorial_claim",
          do: Map.put(row, :owned, own != nil and own.id == row.id), else: row
      end)
      {:ok, Map.merge(snapshot, %{instances: instances, territory_protected_bounds: Territory.protected_bounds()})}
    end
  end
end
