# Texsta native BBMODEL bridge

## Scope
This adapter invokes the existing `scripts/sera_texture_uv.gd` kernel in an isolated Godot project, not a Python replacement. Python handles BBMODEL face identifiers, flat-color sampling, batching, and lossless structural round-trip. It is not the full interactive Texsta GUI or a general texture-detail transfer tool.

## Disconnected production
1. Run `.github/workflows/texsta_native_bbmodel_production.yml` by workflow_dispatch, or use the dedicated production branch request trigger. This is production tooling, not game CI.
2. Retrieve artifact `texsta-native-runtime` (Godot 4.7.2 official archive, exact source, adapter, SHA256SUMS).
3. Extract, verify `sha256sum -c SHA256SUMS`, extract the inner Godot archive and make the executable available. Python requires numpy, pillow, shapely >=2.
4. Run:
```sh
python tools/texture_studio/native_bbmodel_bridge.py INPUT.bbmodel OUTPUT.bbmodel --work NEW_WORK_DIR --godot /absolute/path/to/Godot_v4.7.2-stable_linux.x86_64 --density 12
```
Use `--allow-partial` only when retaining unsupported faces with their original UVs is intentional. The tool refuses existing output/work directories, checks source hash, preserves geometry/hierarchy/animation, and reports native UV positive-area overlap above 1e-10 normalized units per triangle pair. It does not certify visual quality, pixel bleed or game readiness.

## Observations (2026-12-08)
- Production run 48022559813: native 153/196 Standard faces, 306 triangles, 153 charts, one 1024 atlas, 43 source faces preserved; zero native positive-area UV overlaps above threshold.
- Runtime delivery run 48022806868: runtime artifact 16149732955; downloaded and SHA256 verified; engine 4.7.2 stable official ed1daf0bf.
- Offline SERA V16 flat-color model: native 23,689/23,698 original faces, 24,201 triangles, five native 1024 atlases, 9 unsupported faces preserved, zero detected positive-area overlaps, geometry/hierarchy/25 animations unchanged. All original face centroid RGBA samples differ by at most 1 channel unit, all opaque. Some batches reduce requested density from 12 to 6. Output retains one source atlas, six textures total. Visual approval pending; no claim of full surface/pixel equivalence.
- Kernel SHA256: 524459c7b4bef2a9222c0794decd5b6bbdab51aca0aef3fdf30ccee50c482b48.

## Limits
Only rigid mesh elements with embedded PNG textures in generic BBMODEL. Flat colors are inferred from inset face samples; gradients, transparency, concave/degenerate faces, incompatible corners are not guaranteed to transfer. No changes to game runtime, CI, mesh topology, animations or original models. Production artifacts expire; regenerate rather than assuming the archive is permanent.
