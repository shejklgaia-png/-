# Equipment Pages publication request

- Requested: 2026-12-01 (JST), explicit user instruction to execute publication.
- Required source baseline: `1246ef4ab6409b91a206c3fd6705693b84fa036a` (production publication permission fix).
- Target: official SERA equipment intake, `?part=T03`.
- Required functionality: R24-M2 candidate, flat armor shading, torso 143%, neck 120%, shoulder/waist XYZ offsets, draft and EXPORT values.
- Trigger: existing production-only `equipment-pages-publish.yml` on main changes under `tools/equipment_intake/**`.
- Publication receipt: deployed `build-version.json` and Pages deployment result. A request is not evidence of successful publication.
- No game CI/test execution or AI image generation requested.

## 2026-12-01 JST — torso attachment editor republication
- Explicit publication request for PR #1641, merged source `9c2a28949f8d18e8a190faaef9057e037413f58c`.
- Publish latest main, including eight torso attachment points, per-axis offsets, native markers and EXPORT schema. Rebuild shell and native WASM/PCK together.
- Trigger existing production-only workflow; no game CI or tests. Verify deployed revision separately via build-version.json.
