# Equipment Pages publication request

- Requested: 2026-12-01 (JST), explicit user instruction to execute publication.
- Required source baseline: `1246ef4ab6409b91a206c3fd6705693b84fa036a` (production publication permission fix).
- Target: official SERA equipment intake, `?part=T03`.
- Required functionality: R24-M2 candidate, flat armor shading, torso 143%, neck 120%, shoulder/waist XYZ offsets, draft and EXPORT values.
- Trigger: existing production-only `equipment-pages-publish.yml` on main changes under `tools/equipment_intake/**`.
- Publication receipt: deployed `build-version.json` and Pages deployment result. A request is not evidence of successful publication.
- No game CI/test execution or AI image generation requested.
