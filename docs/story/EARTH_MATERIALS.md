# Earth terrain material setup

First visual-only vertical slice. Powered by Poly Haven (CC0):
- [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock)
- [Rocky Terrain](https://polyhaven.com/a/rocky_terrain)
- [API](https://polyhaven.com/our-api)

Run from repository root with Python 3.10+:

```sh
python3 scripts/setup_earth_materials.py
mix assets.build
node clients/tauri/scripts/build-native-assets.mjs
```

Then rebuild/restart your normal native client; its phone SBS gateway receives the compiled embedded assets. Windows: use python instead of python3. Cache is ~/.cache/spacenova/earth-materials; --offline reuses cached metadata/maps. Do not commit generated earth_material_data.mjs or raw source/cache files. Build-time downloader checks map lengths, file signatures and API MD5; records SHA256 in generated module. No live API or external texture fetch during play. API source revision is not yet pinned across separate clean builds. The checked-in empty module intentionally preserves the previous vertex-color fallback. Release workflow prepares the maps before packaging; an upstream outage may fail that build. Production rollout still needs owner review.

Desktop: 6 shared 1K maps, world-coordinate triplanar sampling, slope-based blend, approximate tangent perturbation of the geometry normal, roughness maps, fade to existing vertex colors at 280–950 game metres. Mobile/low-power: 2 shared 1K albedo maps, planar projection, 100–360 fade. Both retain identical geometry and collision. No displacement, material/landcover classification or vegetation change. Typical uncompressed mipmapped RGBA upper estimate: ~32 MiB desktop / ~11 MiB mobile, not a measured allocation.

Acceptance: run setup, verify all six downloads and generated module, mix precommit, npm test --prefix apps/spacenova_web/assets; build native assets and confirm shader compiles in desktop and phone SBS; inspect tiling, slopes, texture scale, transition, frame time and VRAM. Node shader-source tests do not substitute for real WebGL compilation. No GPU or real download verification performed in editing environment.

Downloader compatibility: the API uses Diffuse, nor_gl and Rough rather than filename suffixes. Existing cached metadata can be reused. Missing maps now report the available channel names. Local live download verification pending.
