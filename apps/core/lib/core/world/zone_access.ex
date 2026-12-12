defmodule Core.World.ZoneAccess do
  @moduledoc """
  Server-owned playable zone admission policy. A geographic address and a
  development preview never confer access. The publication loader is not
  implemented yet: the runtime registry is intentionally empty.

  The explicit staging switch preserves the existing development route until
  the EQG compiler, release validator and saved-pose recovery are integrated.
  When enabled there is no procedural-terrain fallback for admission.
  """

  @gateway "sol:surface:earth:arrival_site"
  @max_local 40_000_000

  def enforced?, do: Application.get_env(:core, :enforce_published_zones, false) == true

  @doc "No published releases exist until the trusted release loader is implemented."
  def published_registry, do: %{}

  @doc """
  Pure authorization against an already trusted, validated release registry.
  A release covers a rectangular local footprint, not the entire parent
  geographic tile. Callers must supply coordinates in the region's metre frame.
  This function does not perform artifact validation; never pass client data
  as the registry. The runtime registry remains empty in this increment.
  """
  def authorize(registry, region, x, z)
      when is_map(registry) and is_binary(region) and is_number(x) and is_number(z) do
    case Map.get(registry, region) do
      %{status: :published, revision: revision, format: :eqg,
        bounds_m: {min_x, max_x, min_z, max_z}}
      when is_integer(revision) and revision > 0 and
             is_number(min_x) and is_number(max_x) and
             is_number(min_z) and is_number(max_z) ->
        if min_x >= -@max_local and max_x <= @max_local and
             min_z >= -@max_local and max_z <= @max_local and
             min_x < max_x and min_z < max_z and
             x >= min_x and x <= max_x and z >= min_z and z <= max_z do
          :ok
        else
          {:error, :zone_unavailable}
        end

      _ ->
        {:error, :zone_unavailable}
    end
  end

  def authorize(_, _, _, _), do: {:error, :zone_unavailable}

  def entry(region, x, z) do
    if enforced?(), do: authorize(published_registry(), region, x, z), else: :ok
  end

  def gateway_entry, do: entry(@gateway, 0.0, 8.0)

  # One region, one convex footprint: checking both endpoints also keeps the
  # entire straight movement segment inside it. Future cross-zone handoff
  # must independently authorize and load the destination.
  def gateway_step?(x, z, next_x, next_z) do
    entry(@gateway, x, z) == :ok and entry(@gateway, next_x, next_z) == :ok
  end
end
