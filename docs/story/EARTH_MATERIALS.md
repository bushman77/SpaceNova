# Earth terrain materials

The Earth arrival renderer imports the checked-in grass and rock texture pack from `apps/spacenova_web/assets/js/game/earth_material_data.mjs`. The ordinary Phoenix, Tauri and headset asset builds include the same pack. Launching a client or building a release requires no terrain download, local cache or launch flag.

The desktop renderer shares six 1K maps across terrain tiles. It blends grass and rock by slope, using world-coordinate triplanar sampling for colour, normals and roughness. Detail fades into the terrain vertex colours between 280 and 950 game metres. The low-power renderer uses the two colour maps with planar projection and a 100–360 metre fade.

## Artwork and updates

Poly Haven supplies both materials under CC0.

- [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock)
- [Rocky Terrain](https://polyhaven.com/a/rocky_terrain)

To deliberately refresh the artwork, maintainers can run `python3 scripts/setup_earth_materials.py` and commit the updated module. The script validates image sizes, signatures and provider checksums, then records each map's SHA-256 digest. Keep raw downloads in the local cache. The renderer test checks that all six maps are present and match their recorded digests.
