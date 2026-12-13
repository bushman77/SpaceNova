// Test fixture only; not imported by any client module.
// The authoritative commissioned layout, transcribed from a live development
// server: Core.World.SurfaceStructures.preview/0 with the owner-verified
// imported DEM (terrain fingerprint adfd4aad...), passed through
// SurfaceStructureLayout.build/1, which centres each wall rect and the bounds
// roof. Keeping the real geometry as the fixture is what proves the decoration
// derives from the server rather than from assumptions about it.
export const id = name => "sol:surface:earth:continental_gateway:" + name
const centred = (facility, kind, [x0, x1, z0, z1], base, height) => ({
  facility_id: id(facility), kind,
  x: (x0 + x1) / 2, z: (z0 + z1) / 2,
  width_m: x1 - x0, depth_m: z1 - z0, base_m: base, height_m: height,
})

export const COMMISSIONED_BOXES = [
  // Shuttle terminal, 18 high, six-wide east entrance.
  ...[[-70, -50, -20, -19.6], [-70, -50, 19.6, 20], [-70, -69.6, -20, 20],
      [-50.4, -50, -20, -3.0], [-50.4, -50, 3.0, 20]]
    .map(rect => centred("shuttle_terminal", "wall", rect, 0, 18)),
  centred("shuttle_terminal", "roof", [-70, -50, -20, 20], 18, 0.3),
  // Freight depot, 24 high, closed.
  ...[[50, 70, -60, -59.6], [50, 70, -20.4, -20], [50, 50.4, -60, -20],
      [69.6, 70, -60, -20]]
    .map(rect => centred("freight_depot", "wall", rect, 0, 24)),
  centred("freight_depot", "roof", [50, 70, -60, -20], 24, 0.3),
  // Freight inspection office, 16 high, six-wide west entrance, two furniture pieces.
  ...[[50, 70, 20, 20.4], [50, 70, 49.6, 50], [50, 50.4, 20, 32.0],
      [50, 50.4, 38.0, 50], [69.6, 70, 20, 50]]
    .map(rect => centred("freight_office", "wall", rect, 0, 16)),
  centred("freight_office", "roof", [50, 70, 20, 50], 16, 0.3),
  centred("freight_office", "counter", [60, 63, 24, 31], 0, 4.5),
  centred("freight_office", "workstation", [60, 64, 40, 44], 0, 4.0),
]
