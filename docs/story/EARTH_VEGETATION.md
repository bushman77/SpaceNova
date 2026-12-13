# Earth vegetation and tree LOD

Run the existing terrain virtualenv interpreter from repository root:

```sh
"$HOME/.venvs/spacenova-terrain/bin/python" scripts/setup_earth_vegetation.py
```

Uses ESA WorldCover 2021 v200 (CC BY 4.0, https://doi.org/10.5281/zenodo.7254221), reads the two intersecting 3-degree COGs and resamples nearest-neighbor to the same WGS84 AEQD arrival frame as the local DEM. Crop 800×800 at 20 m; class 10 only permits trees. --offline uses cached crop; --source-dir accepts local TIFFs. No live fetch during gameplay. Geographic data is current-era inspiration, not a future Earth species census. Pine/fir selected by an elevation heuristic; LANDFIRE and canopy density still need integration.

## Poly Haven models (CC0)

Download [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) and [Fir Tree 01](https://polyhaven.com/a/fir_tree_01). In Blender isolate one upright tree per file, simplify mesh and use 1K or smaller maps, export self-contained GLB 2.0 with embedded images, no Draco/meshopt, animations or skins. Each GLB <=8 MiB, <=15,000 triangles and <=8 mesh primitives; single-material mesh primitives. The importer rejects oversize files; it does not automatically decimate or validate species.

```sh
python3 scripts/setup_earth_tree_models.py --pine /path/to/pine.glb --fir /path/to/fir.glb
```

Unreviewed generated modules stay local. For the owner-approved planetary-civilization milestone, the verified optimized tree LOD module and attributed WorldCover crop may be checked in as a reviewed build-input snapshot. Until those actual payloads are committed, clean builds use fallback. Do not commit original Blender archives, extracted source assets, raw WorldCover tiles or caches. Embedded GLBs load via parseAsync; same geometry normalized to one unit height, instanced per primitive. Invalid or absent GLBs retain fallback.

## Distance tiers

Desktop: <=110 m near (24), <=500 m middle (700), <=1600 m far (3500).
Low-power: <=65 m near (6), <=250 m middle (180), <=950 m far (1000).
Overflow drops to lower tier; far overflow culled. Near uses optimized GLB when loaded, otherwise same layered tree geometry as middle; far is low-poly silhouette, not a textured billboard yet. Candidate positions fixed; LOD recomputed after 12 m movement or tile change. No tree collision, logging or harvest.

Run npm test --prefix apps/spacenova_web/assets and mix precommit, rebuild native assets and test desktop/SBS. Check forest distribution, model scale, alpha foliage, LOD transitions, frame time and memory. No real asset imports or GPU tests run in editing environment.

## Original Blender archives

If the 4K Poly Haven archives are already in Downloads, run `python3 scripts/inspect_earth_tree_sources.py`. The tool caches extracted sources under ~/.cache/spacenova/tree-sources and uses Blender with autoexec disabled to inventory objects and textures. Allow sufficient disk space for extracted files. The output is diagnostic only; use it to identify complete tree specimens before generating LODs. No originals modified. Use --pine/--fir to override archive paths.

## Automated near-model preparation from local ZIPs

Run `python3 scripts/prepare_earth_tree_models.py` after source inspection. Selects pine b LOD2 and fir c LOD2, decimates to 14k target (15k hard limit), preserves UVs, resizes maps to 1024px, retries 512px if GLB exceeds 8 MiB, validates textured alpha-cutout foliage and UVs, then embeds both models. Source archives and cached blend files are not saved or modified. Optimized GLBs are also copied into the source cache. Use `--texture-size 512` for a smaller initial pack. Actual Blender export and visual validation pending; middle/far tiers still use procedural geometry.

Export compatibility: built-in GLTFLoader material/UV extensions are permitted; decoder-dependent and unknown required extensions remain rejected. Blender export explicitly disables Draco, skins and morphs. Required/used extension names are printed before validation. For a smaller pack, run `python3 scripts/prepare_earth_tree_models.py --texture-size 512`.

Blender 4.2+ uses shader-node alpha cutoff for glTF MASK; the preparer explicitly connects original twig diffuse and alpha maps through ROUND (0.5 threshold). Legacy 4.1 uses CLIP. Validation checks each twig material and embedded PNG alpha channel; missing UVs now report source attributes. A validated specimen is retained in the local cache even if the other fails. Actual 4.5 export and visual check pending.

Fir compatibility: if native UV layers are absent but the original UVMap is CORNER/FLOAT_VECTOR, recover its first two components on the working mesh copy, preserving the original channel name and exact corner ordering. Validate count, finite values, nondegeneracy and read-back. No re-unwrap or source mutation. Blender verification pending.

## Textured distance tiers

After successful near preparation run `python3 scripts/prepare_earth_tree_lods.py --blender /path/to/blender`. Reuses cached verified near GLBs, renders original LOD2 tree in a separate Blender Cycles CPU scene with transparent 512px RGBA output, then decimates middle GLB to 1900 target / 2000 hard cap at 256px maps (3 MiB cap). Replaces the generated pack atomically only when both species pass. No additional downloads. Desktop near/middle/cross/far distances 110/250/500/1600m with caps 24/96/700/3500; low power 65/125/250/950m caps 6/24/180/1000. Cross uses 4 triangles and far 2, upright viewer-facing on position updates, shared texture and alpha test, no extra runtime dependencies. Existing near-only packs still work; missing variants fall back. Verify actual Blender renders, color/coverage, LOD transitions, desktop and SBS frame time. Near foliage darkness/sparsity is not fixed by this pass; revisit source silhouette and lighting after testing.

## Extended forest visibility

Desktop near/middle/cross ranges 250/700/1200 m, far follows selected surface terrain view up to 4 km; caps 96/384/1400/6500. SBS 110/300/600/1450 m, caps 12/72/420/1400. Distant overflow uses stable sampling across visible slopes. Missing mesh tiers prefer available textured impostors; missing images still use procedural fallback and log diagnostics. Run `python3 scripts/prepare_earth_tree_lods.py --check` before rebuilding to verify all six cached payloads in generated module. Lower foliage alpha cutoff and modest brightness adjustment are experiments, not proof of corrected conifer silhouette. Compare cached original-source impostor PNGs against in-game near mesh before changing source specimens or decimation. Desktop/SBS performance and appearance pending.

Middle export correction: source decimation target remains 1900, but observed pine exported 4986 triangles. Actual hard cap now 6000 triangles / 3 MiB, enforced offline and in renderer. Middle instance caps 256 desktop, 48 low-power; ranges unchanged. Export only active scene and remove temporary render scene before GLB export. Validated PNG retained even if middle validation fails. Actual Blender rerun and performance verification pending.

Middle model foliage preservation: new builds request a 5500-triangle material-aware budget, with up to 70% or more for existing twig geometry where available. Separate material parts retain original UVs; whole connected foliage islands are sampled across crown height before independent decimation fallback. Actual 6000 cap and MASK validation remain enforced. Run with `--reuse-cache` to skip previously validated middle GLBs and impostors. Existing near models unchanged. Actual fir export and visuals pending.

Middle budget revision: material-aware fir measured 9715 triangles before export. The actual cap is now 12000 triangles and 4 MiB per middle GLB. Existing distances and caps remain, but the planner additionally bounds total middle geometry at 1,536,000 triangles desktop / 288,000 SBS using actual loaded mesh triangle counts (unknown variants reserve 12000; loaded impostor fallback costs 4). Overflow goes to cheaper tiers. Export and in-game verification pending.

## SBS mobile texture compatibility

Owner confirmed complete pack and desktop forest, then persistent white trees in phone SBS. Low-power mesh materials now use only decoded diffuse/alpha map with unlit MeshBasicMaterial (same UV transform and color factor), no PBR/normal/specular path, preserved depth/fog/cutout. Any missing or undecoded diffuse map rejects the whole mesh in favor of available textured impostor. Console logs species, tier and map dimensions. This is a compatibility mitigation, not a confirmed diagnosis; test on phone after native rebuild and reconnect. Desktop remains unchanged; existing pack is reused.

## Milestone merge and reproducible forest assets

Owner confirmed the six-payload pack passed `prepare_earth_tree_lods.py --check`, desktop forest rendered without cones, and SBS appearance was satisfactory following mobile compatibility changes. Record exact local tests before merge. Preserve the two reviewed generated modules `earth_tree_models_data.mjs` and `earth_vegetation_data.mjs` together, not the raw source archives. Tree derivatives are from Poly Haven pine_tree_01 and fir_tree_01 (CC0; links above). The WorldCover crop is adapted from ESA WorldCover 2021 v200 under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), with embedded attribution and source DOI above. The existing release workflow prepares terrain material maps separately. The local Copernicus DEM pair and global elevation packs remain separate deployment inputs pending redistribution review and matched server/client rollout; do not silently stage them. No skill or technology tree changes in this milestone.
