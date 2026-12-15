defmodule Core.Industry.Anchor do
  @moduledoc """
  Commissioned physical interaction point. Canonical coordinates alone do not
  authorize access: the authoritative world must supply its current verified
  revision and the pilot's actual position, session and ground support.
  """
  alias Core.Universe.SurfaceCoordinates

  @enforce_keys [:id, :kind, :address, :radius_m, :height_tolerance_m, :revision]
  defstruct [:id, :kind, :address, :radius_m, :height_tolerance_m, :revision,
             commissioned: false, powered: false]

  def accessible?(%__MODULE__{} = anchor, facts) when is_map(facts) do
    with true <- anchor.commissioned == true,
         true <- is_binary(anchor.revision) and byte_size(anchor.revision) > 0,
         true <- facts[:revision] == anchor.revision,
         true <- facts[:connected] == true and facts[:ground_supported] == true,
         true <- is_number(anchor.radius_m) and anchor.radius_m > 0,
         true <- is_number(anchor.height_tolerance_m) and anchor.height_tolerance_m >= 0,
         {:ok, offset} <- SurfaceCoordinates.local_offset(anchor.address, facts[:position]),
         true <- abs(offset.up_m) <= anchor.height_tolerance_m do
      offset.east_m * offset.east_m + offset.north_m * offset.north_m <=
        anchor.radius_m * anchor.radius_m
    else
      _ -> false
    end
  end

  def accessible?(_, _), do: false

  def usable?(%__MODULE__{} = anchor, facts),
    do: anchor.powered == true and accessible?(anchor, facts)

  def usable?(_, _), do: false
end
