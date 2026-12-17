defmodule Core.World.ClaimPiece do
  @moduledoc "Derive placement, structural support and collision from bounded claim grid records."
  alias Core.World.{ClaimFoundation, ConstructionBlueprints}
  @max_pieces Core.World.Territory.max_pieces()
  @cells Core.World.Territory.cell_range()
  @directions [{0, -1}, {-1, 0}, {0, 1}, {1, 0}]
  @supports ~w(wall doorway wide_passage window slit_wall column pillar)
  def sockets, do: ~w(edge0 edge1 edge2 edge3 floor roof post access flight fixture)
  @last_level Core.World.Territory.storeys() - 1
  @levels 0..@last_level
  @pitch 2.56
  def pitch, do: @pitch
  def cost(%{shape: shape, granite: base}, level) when shape in ["deck", "flight"], do: base + 2 * level
  def cost(b, _level), do: b.granite

  @doc """
  Granite returned by demolishing a piece or foundation: three quarters of what
  it cost to build, rounded down, but never nothing. Teardown is deliberately
  lossy so that rebuilding a base is not free; the territorial claim device
  itself is still recovered whole.
  """
  def refund(granite) when is_integer(granite) and granite > 0, do: max(1, div(granite * 3, 4))
  def key(cell, socket, 0), do: key(cell, socket)
  def key(cell, socket, level), do: "#{key(cell, socket)}:#{level}"
  def key({i, j}, socket), do: "#{i}:#{j}:#{socket}"

  def project(claim, b, %{yaw: yaw} = proposal, terrain) when is_number(yaw) and abs(yaw) <= 3.141592654 do
    turn = round(yaw / (:math.pi() / 2))
    q = Integer.mod(turn, 4)
    level = Map.get(proposal, :level, 0)
    with true <- level in @levels,
         true <- abs(yaw - turn * :math.pi() / 2) < 1.0e-6,
         {:ok, {i,j} = cell} <- ClaimFoundation.cell(%{proposal | yaw: 0.0}, claim),
         {:ok, rise} <- rise(claim, b, cell, q, terrain),
         record = put_container(%{"level" => level, "i" => i, "j" => j, "q" => q,
           "rise" => rise, "id" => b.id}, Map.get(proposal, :container)),
         {:ok, p} <- describe(claim, record),
         false <- Map.has_key?(claim.pieces, key(cell, p.socket, level)),
         {:ok, existing} <- restore(claim),
         :ok <- check_support(p, existing, claim) do
      {:ok, p, record}
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_or_occupied_socket}
    end
  end
  def project(_, _, _, _), do: {:error, :invalid_placement}

  defp rise(claim, %{socket: "access"}, cell, q, terrain) do
    %{x: x, z: z} = ClaimFoundation.proposal(claim, cell)
    {dx, dz} = Enum.at(@directions, q)
    top = claim.foundation_top_y
    with true <- is_number(top),
         {:ok, low} <- terrain.ground.(x - dx, z - dz),
         height = top - low,
         true <- height >= 0.05 and height <= 2.0,
         true <- Enum.all?(for(a <- 0..8, b <- 0..8, do: {a/4-1, b/4-1}), fn {u, v} ->
           case terrain.ground.(x + u, z + v) do
             {:ok, y} -> y <= low + height * (1 + u*dx + v*dz) / 2 + 0.04
             _ -> false
           end
         end) do
      {:ok, height}
    else
      _ -> {:error, :unsupported_approach}
    end
  end
  defp rise(_, _, _, _, _), do: {:ok, 0.0}

  def restore(%{pieces: records} = claim) when is_map(records) and map_size(records) <= @max_pieces do
    cells = ClaimFoundation.built_cells(claim)
    pieces = for {k, %{"key" => receipt} = r} <- Enum.sort(records),
                 is_binary(receipt) and byte_size(receipt) in 1..128,
                 {:ok, p} <- [describe(claim, r)], k == key({p.i, p.j}, p.socket, p.level), do: p
    if length(pieces) == map_size(records) and supported?(pieces, cells),
      do: {:ok, pieces}, else: {:error, :piece_support_required}
  end
  def restore(_), do: {:error, :invalid_claim_pieces}

  defp check_support(piece, pieces, claim) do
    if supported?([piece | pieces], ClaimFoundation.built_cells(claim)),
      do: :ok, else: {:error, :piece_support_required}
  end

  # Validate every dependency bottom-up, including when removing a lower piece.
  # Only reinforced decks carry another storey. Ordinary roofs are terminal.
  defp supported?(pieces, foundations) do
    by_level = Enum.group_by(pieces, & &1.level)
    Enum.reduce_while(@levels, {MapSet.new(foundations), %{}}, fn level, {floor, shafts} ->
      layer = Map.get(by_level, level, [])
      slots = Map.new(layer, &{{{&1.i, &1.j}, &1.socket}, &1})
      supports = MapSet.new(for p <- layer, p.blueprint.shape in @supports, do: {p.i, p.j})
      decks = MapSet.new(for p <- layer, p.blueprint.shape == "deck", do: {p.i, p.j})
      flights = for p <- layer, p.socket == "flight", into: %{}, do: {{p.i, p.j}, {p.dx, p.dz}}
      valid = Enum.all?(layer, fn p ->
        cell = {p.i, p.j}
        neighbor = {p.i + p.dx, p.j + p.dz}
        built = MapSet.member?(floor, cell)
        case p.blueprint.socket do
          "access" -> level == 0 and not built and MapSet.member?(floor, neighbor)
          "post" -> built and (level > 0 or cell != {0, 0}) and not Map.has_key?(flights, cell)
          "roof" -> built and not Map.has_key?(flights, cell) and roof_support?(cell, supports, floor)
          "edge" ->
            opposite = "edge" <> Integer.to_string(rem(p.q + 2, 4))
            built and not Map.has_key?(slots, {neighbor, opposite})
          "floor" -> built
          # A crate stands on its own supporting cell. It may not occupy the
          # console cell or a stair shaft, which are already spoken for.
          "fixture" ->
            built and (level > 0 or cell != {0, 0}) and not Map.has_key?(flights, cell)
          "flight" ->
            # Stacked open flights share a direction and keep the shaft clear.
            back = {p.i - p.dx, p.j - p.dz}
            (built or shafts[cell] == {p.dx, p.dz}) and (level > 0 or cell != {0, 0}) and
              MapSet.member?(floor, back) and MapSet.member?(decks, neighbor) and
              not Map.has_key?(flights, back) and
              not Map.has_key?(slots, {back, "edge#{p.q}"}) and
              not Map.has_key?(slots, {cell, "edge#{rem(p.q+2,4)}"}) and
              not Map.has_key?(slots, {cell, "edge#{p.q}"}) and
              not Enum.any?(Map.get(by_level, level+1, []), fn other ->
                {other.i,other.j} == neighbor and other.socket == "edge#{rem(p.q+2,4)}"
              end)
        end
      end)
      if valid, do: {:cont, {decks, flights}}, else: {:halt, false}
    end) != false
  end

  # Only direct supports count as endpoints. Never let roofs support each
  # other in a cycle, even after demolition or a server restart.
  defp roof_support?({i, j} = cell, supports, cells) do
    supported_side = fn dx, dz ->
      1..4
      |> Stream.map(fn n -> {i + n * dx, j + n * dz} end)
      |> Stream.take_while(&(&1 in cells))
      |> Enum.any?(&(&1 in supports))
    end

    cell in supports or
      (supported_side.(1, 0) and supported_side.(-1, 0)) or
      (supported_side.(0, 1) and supported_side.(0, -1))
  end

  defp describe(%{foundation_top_y: top} = claim,
                %{"i" => i, "j" => j, "q" => q, "id" => id, "rise" => rise} = record)
       when i in @cells and j in @cells and q in 0..3 and is_number(top) and is_number(rise) do
    level = Map.get(record, "level", 0)
    with true <- level in @levels,
         true <- ClaimFoundation.inside?(claim, {i, j}),
         {:ok, b} <- ConstructionBlueprints.fetch(id),
         true <- b.socket != "foundation",
         true <- level < @last_level or b.shape not in ["deck", "flight"],
         open = Map.get(record, "open", true),
         true <- is_boolean(open),
         container = Map.get(record, "container"),
         true <- container?(b, container),
         true <- ((b.socket == "access" and rise >= 0.05 and rise <= 2.0) or
                   (b.socket != "access" and rise == 0)) do
      {dx, dz} = Enum.at(@directions, q)
      [w,h,d] = b.size_m
      offset = if b.socket == "edge", do: 1 - d/2, else: 0
      x = claim.x + 2*i + dx*offset
      z = claim.z + 2*j + dz*offset
      y = top + level * @pitch + (if b.socket == "roof", do: 2.4, else: -rise)
      socket = if b.socket == "edge", do: "edge#{q}", else: b.socket
      box = fn shift, width ->
        cx = x + dz*shift
        cz = z - dx*shift
        {a, c} = if dx == 0, do: {width/2, d/2}, else: {d/2, width/2}
        %{min_x: cx-a, max_x: cx+a, min_z: cz-c, max_z: cz+c}
      end
      bounds = box.(0, w)
      solid = cond do
        b.socket in ["floor", "roof", "access", "flight"] -> []
        b.shape == "doorway" and not open -> [bounds]
        b.shape in ["doorway", "wide_passage"] ->
          pier = if b.shape == "doorway", do: 0.40, else: 0.16
          for side <- [-1, 1], do: box.(side * (w-pier)/2, pier)
        true -> [bounds]
      end
      piece = %{blueprint: b, level: level, q: q, x: x, y: y, z: z, yaw: q * :math.pi() / 2, i: i, j: j,
        dx: dx, dz: dz, socket: socket, height: if(rise > 0, do: rise, else: h),
        bounds: bounds, solid: solid}
      piece = if b.shape == "doorway", do: Map.put(piece, :open, open), else: piece
      {:ok, if(is_binary(container), do: Map.put(piece, :container, container), else: piece)}
    else
      _ -> :error
    end
  end
  defp describe(_, _), do: :error

  # Every container carries a server-minted identity so that a crate rebuilt on
  # the same cell cannot inherit the contents of the one demolished before it.
  defp container?(%{socket: "fixture"}, id), do: is_binary(id) and byte_size(id) == 36
  defp container?(_, id), do: is_nil(id)

  defp put_container(record, id) when is_binary(id), do: Map.put(record, "container", id)
  defp put_container(record, _), do: record

  def approach(pieces, x, z) do
    Enum.find_value(pieces, fn
      %{socket: "access"} = p when abs(p.x-x) <= 1 and abs(p.z-z) <= 1 ->
        t = (1 + (x-p.x)*p.dx + (z-p.z)*p.dz)/2
        f = if p.blueprint.shape == "stairs", do: ceil(t*8)/8, else: t
        p.y + p.height*f
      _ -> nil
    end)
  end
end
