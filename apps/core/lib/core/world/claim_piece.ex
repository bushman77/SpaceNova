defmodule Core.World.ClaimPiece do
  @moduledoc "Derive placement, structural support and collision from bounded claim grid records."
  alias Core.World.{ClaimFoundation, ConstructionBlueprints}
  @max_pieces Core.World.Territory.max_pieces()
  @cells Core.World.Territory.cell_range()
  @directions [{0, -1}, {-1, 0}, {0, 1}, {1, 0}]
  @supports ~w(wall doorway wide_passage window slit_wall column pillar)
  def sockets, do: ~w(edge0 edge1 edge2 edge3 floor roof post access)
  def key({i, j}, socket), do: "#{i}:#{j}:#{socket}"

  def project(claim, b, %{yaw: yaw} = proposal, terrain) when is_number(yaw) and abs(yaw) <= 3.141592654 do
    turn = round(yaw / (:math.pi() / 2))
    q = Integer.mod(turn, 4)
    with true <- abs(yaw - turn * :math.pi() / 2) < 1.0e-6,
         {:ok, {i,j} = cell} <- ClaimFoundation.cell(%{proposal | yaw: 0.0}, claim),
         {:ok, rise} <- rise(claim, b, cell, q, terrain),
         record = %{"i" => i, "j" => j, "q" => q, "rise" => rise, "id" => b.id},
         {:ok, p} <- describe(claim, record),
         false <- Map.has_key?(claim.pieces, key(cell, p.socket)),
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
                 {:ok, p} <- [describe(claim, r)], k == key({p.i, p.j}, p.socket), do: p
    if length(pieces) == map_size(records) and Enum.all?(pieces, &supported?(&1, pieces, cells)),
      do: {:ok, pieces}, else: {:error, :piece_support_required}
  end
  def restore(_), do: {:error, :invalid_claim_pieces}

  defp check_support(piece, pieces, claim) do
    if supported?(piece, pieces, ClaimFoundation.built_cells(claim)),
      do: :ok, else: {:error, :piece_support_required}
  end

  defp supported?(p, pieces, cells) do
    cell = {p.i, p.j}
    neighbor = {p.i + p.dx, p.j + p.dz}
    case p.blueprint.socket do
      "access" -> cell not in cells and neighbor in cells
      "post" -> cell in cells and cell != {0, 0}
      "roof" -> cell in cells and roof_support?(cell, pieces, cells)
      "edge" -> cell in cells and not Enum.any?(pieces, fn other ->
        {other.i, other.j} == neighbor and other.blueprint.socket == "edge" and
          other.dx == -p.dx and other.dz == -p.dz
      end)
      "floor" -> cell in cells
    end
  end

  # Only direct supports count as endpoints. Never let roofs support each
  # other in a cycle, even after demolition or a server restart.
  defp roof_support?({i, j} = cell, pieces, cells) do
    supports = for p <- pieces, p.blueprint.shape in @supports, do: {p.i, p.j}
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
    with true <- ClaimFoundation.inside?(claim, {i, j}),
         {:ok, b} <- ConstructionBlueprints.fetch(id),
         true <- b.socket != "foundation",
         open = Map.get(record, "open", true),
         true <- is_boolean(open),
         true <- ((b.socket == "access" and rise >= 0.05 and rise <= 2.0) or
                   (b.socket != "access" and rise == 0)) do
      {dx, dz} = Enum.at(@directions, q)
      [w,h,d] = b.size_m
      offset = if b.socket == "edge", do: 1 - d/2, else: 0
      x = claim.x + 2*i + dx*offset
      z = claim.z + 2*j + dz*offset
      y = top + (if b.socket == "roof", do: 2.4, else: -rise)
      socket = if b.socket == "edge", do: "edge#{q}", else: b.socket
      box = fn shift, width ->
        cx = x + dz*shift
        cz = z - dx*shift
        {a, c} = if dx == 0, do: {width/2, d/2}, else: {d/2, width/2}
        %{min_x: cx-a, max_x: cx+a, min_z: cz-c, max_z: cz+c}
      end
      bounds = box.(0, w)
      solid = cond do
        b.socket in ["floor", "roof", "access"] -> []
        b.shape == "doorway" and not open -> [bounds]
        b.shape in ["doorway", "wide_passage"] ->
          pier = if b.shape == "doorway", do: 0.40, else: 0.16
          for side <- [-1, 1], do: box.(side * (w-pier)/2, pier)
        true -> [bounds]
      end
      piece = %{blueprint: b, x: x, y: y, z: z, yaw: q * :math.pi() / 2, i: i, j: j,
        dx: dx, dz: dz, socket: socket, height: if(rise > 0, do: rise, else: h),
        bounds: bounds, solid: solid}
      {:ok, if(b.shape == "doorway", do: Map.put(piece, :open, open), else: piece)}
    else
      _ -> :error
    end
  end
  defp describe(_, _), do: :error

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
