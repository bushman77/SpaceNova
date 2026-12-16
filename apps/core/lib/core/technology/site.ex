defmodule Core.Technology.Site do
  @moduledoc """
  Research geography. Site identity comes from authoritative world coordinates,
  not a technology request or a client-selected system. Today canonical surface
  addresses are SOL-only; expansion addresses must be implemented before a
  non-SOL research trial can be authorized.
  """
  alias Core.Technology.Definition
  alias Core.Universe.{StarSystems, SurfaceCoordinates, SurfaceTransit}

  def valid_definition?(%Definition{research_site: nil}), do: true

  def valid_definition?(%Definition{system: system, research_site: {system, body}})
      when is_binary(system) do
    match?({:ok, _}, StarSystems.fetch(system)) and
      (is_nil(body) or (system == "sol" and SurfaceTransit.surface_capable?(body)))
  end

  def valid_definition?(_), do: false

  def from_address(address) do
    if SurfaceCoordinates.valid?(address), do: {"sol", address.body_id}, else: nil
  end

  def matches?(%Definition{research_site: nil}, _site), do: true
  def matches?(%Definition{research_site: {system, nil}}, {system, body})
      when is_binary(system) and is_binary(body), do: true
  def matches?(%Definition{research_site: {system, body}}, {system, body})
      when is_binary(system) and is_binary(body), do: true
  def matches?(_, _), do: false
end
