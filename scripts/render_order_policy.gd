extends RefCounted
## SERA transparent 3D rendering contract. Never scatter priority literals.
## Godot draws transparent surfaces by priority; depth testing is independent.
## Values are STABLE visual layering roles, not chronological feature numbers.
## Read docs/RENDER_PIPELINE_POLICY_ja.md before adding any 3D effect.
##
## Opaque meshes use the engine's default depth buffer, not these priorities.
## These priorities apply only to transparent/overlay passes.
const NEXUS_CUSTOMIZE_BACKDROP: int = -40 # Opaque-alpha portrait matte must render BEFORE ID silhouette ink (-30).
const AFTERIMAGE: int = -20             # Low-priority temporal ghosts.
const NEXUS_SURFACE_EDGES: int = -10      # Depth-tested gray geometry edges, below NEXUS selection glows.
const PHYSICAL_TINTED_ARMOR: int = 0 # Closed shell color; the opaque witness is visible-ID only.
const ENERGY_OUT_WAVE: int = 10 # EN-empty wave on the machine's own surface; above translucent armor (0), below slashes.
const FACILITY_VFX_FOREGROUND: int = 20  # Smoke/light shafts over shared -30 and crease -29 ink.
const SLASH_VOLUME: int = 100            # Cutout slash volume/lens.
const SLASH_SURFACE: int = 105           # Sword's visible cutting arc.
const SLASH_PARTICLES: int = 110         # Small bright micro-particles.
const SHIELD_IMPACT: int = 115         # Local semi-transparent shield, behind impact sparks.
const HIT_SPARKS: int = 120             # Depth-tested impact square sparks.
const CHARACTER_FOREGROUND: int = 126  # Intentional depthless foreground: legacy SERA, boss muzzle flash.
const DEPTH_TESTED_EMISSIVE: int = 127  # Flames/trails in front of overlay, still depth-tested.
## Godot's render_priority upper bound is +127. Don't increment these
## numbers for a new feature: choose the existing role or redesign the pass.
