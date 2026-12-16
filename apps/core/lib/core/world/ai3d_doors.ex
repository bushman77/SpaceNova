defmodule Core.World.Ai3dDoors do
  @moduledoc "Map-owned automatic and requested entrance groups; no client movement or timing authority."

  @radius 0.30
  @speed 3.6

  def advance(buildings, prior, poses, dt) do
    Map.new(groups(buildings), fn {id, door} ->
      previous = Map.get(prior, id, %{fraction: 0.0, hold: 0.0})
      # Lead distance allows a full opening before a walking pilot arrives.
      # Distances are measured from the entire swept leaf envelope.
      trigger = max(5.0, @speed * door.seconds + 1.5)
      near = Enum.any?(poses, &near?(&1, door.bounds, trigger))
      hold = if near, do: max(1.0, previous.hold - dt), else: max(0.0, previous.hold - dt)
      delta = dt / door.seconds
      fraction =
        if near or hold > 0,
          do: min(1.0, previous.fraction + delta),
          else: max(0.0, previous.fraction - delta)

      {id, %{fraction: fraction, hold: hold}}
    end)
  end

  @doc "Hold a real entrance open on nearby pilot interaction; all coordinates are map-owned."
  def request_open(buildings, states, pose, facility_id) do
    with %{door: door} when not is_nil(door) <-
           Enum.find(buildings, &(Map.get(&1, :facility_id) == facility_id)),
         true <- near?(pose, door.bounds, 2.5) do
      previous = Map.get(states, door.id, %{fraction: 0.0, hold: 0.0})
      {:ok, Map.put(states, door.id, %{previous | hold: max(previous.hold, door.seconds + 3.0)})}
    else
      false -> {:error, :door_out_of_reach}
      _ -> {:error, :door_not_found}
    end
  end

  def gates(buildings, states) do
    for {id, door} <- groups(buildings), fraction(states, id) < 1.0, do: door.bounds
  end

  def public(buildings, states) do
    for building <- buildings, door = Map.get(building, :door), door != nil do
      b = door.bounds
      %{
        kind: :door, facility_id: building.facility_id,
        x: (b.min_x + b.max_x) / 2, z: (b.min_z + b.max_z) / 2,
        width_m: b.max_x - b.min_x, depth_m: b.max_z - b.min_z,
        base_m: 0.2, height_m: 2.59,
        door_fraction: fraction(states, door.id)
      }
    end
  end

  def clear_segment?(gates, {x0, z0}, {x1, z1}) do
    Enum.all?(gates, fn b ->
      with {a, c} <- interval(x0, x1-x0, b.min_x-@radius, b.max_x+@radius),
           {d, e} <- interval(z0, z1-z0, b.min_z-@radius, b.max_z+@radius) do
        max(0.0, max(a,d)) > min(1.0, min(c,e))
      else
        :miss -> true
      end
    end)
  end

  defp groups(buildings) do
    for b <- buildings, door = Map.get(b, :door), door != nil, do: {door.id, door}
  end

  defp fraction(states, id), do: get_in(states, [id, :fraction]) || 0.0

  defp near?(%{x: x, z: z}, b, distance) do
    dx = max(0.0, max(b.min_x-x, x-b.max_x))
    dz = max(0.0, max(b.min_z-z, z-b.max_z))
    dx*dx + dz*dz <= distance*distance
  end

  defp near?(_, _, _), do: false

  defp interval(origin, delta, low, high) do
    if delta == 0 do
      if origin >= low and origin <= high, do: {0.0,1.0}, else: :miss
    else
      a=(low-origin)/delta
      b=(high-origin)/delta
      {min(a,b),max(a,b)}
    end
  end
end
