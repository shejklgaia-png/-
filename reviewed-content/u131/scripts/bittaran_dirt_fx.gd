extends Node3D
## Reusable procedural earth/dust impacts for the boss's attacks and footsteps.
## Soft powder uses CPU particles; stone/grit is a manually grounded
## MultiMesh pool that removes each fragment on contact with Y=0.
## All actual damage remains owned by battle.gd. FX is visual only.
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const SWEEP_TRACK = preload("res://scripts/bittaran_sweep_fx_track.gd")
# v465: nuanced sandy-brown/grey impact dust; all three moves share
# the same runtime-generated noise/alpha sprite (96x96), no asset PNG.
# v454: grayscale, locally concentrated dust; the source foot's actual
# grounded sole is the only FX origin, never a synthetic distant marker.
const DUST_COLOR: Color = Color(0.69, 0.69, 0.69, 0.82)
const EARTH_COLOR: Color = Color(0.31, 0.31, 0.31, 1.0)
const DUST_SPRITE_SIZE: int = 96
# A moving continuous emitter released only ~27 particles/sec during
# the short first sweep stroke, leaving isolated distant smoke blobs.
# A small pooled series of dense world-space bursts fills that footprint.
const SWEEP_EMISSION_INTERVAL: float = 0.045
# 28 x 0.045s = 1.26s: exceeds the 1.12s particle lifetime.
# The old ten-emitter pool restarted live smoke after ~0.45s.
const SWEEP_CLOUD_POOL_SIZE: int = 28
const SWEEP_CLOUD_PARTICLES: int = 36
const SWEEP_MAX_TRACK_STEP_METERS: float = 0.32
# The toe of the laid-out R5 leg peaks near 36 m/s along the floor; only a jump
# beyond this is a break in the track.
const R5_SWEEP_TRACK_SPEED_LIMIT: float = 46.0
const R5_SWEEP_TRACK_MARGIN_METERS: float = 0.035
const SWEEP_REUSE_SAFETY_SECONDS: float = 0.09
# v466: deliberately different physically readable dust/material layers.
# Two tiny procedural sprites, no extra PNG or mobile shader pass.
const DENSE_SOIL_PARTICLES: int = 62
const RISING_POWDER_PARTICLES: int = 72
const ROLLING_SAND_PARTICLES: int = 54
const FLOATING_FINES_PARTICLES: int = 38
const ROCK_CHUNKS_PARTICLES: int = 22
const FLYING_GRIT_PARTICLES: int = 35
# v467: increase launch velocity and keep trajectory in a tight cone.
# Keep the independent heavy soil, fine powder, sand and rock materials.
const DUST_EJECTION_SPEED_MULTIPLIER: float = 1.70
const DUST_EJECTION_SPREAD_MULTIPLIER: float = 0.50
const DUST_EJECTION_GRAVITY_MULTIPLIER: float = 0.62
# v468: debris pieces use custom ground-aware MultiMesh simulation:
# CPUParticles3D itself has no collision event on the GL renderer.
const DEBRIS_FLOOR_Y: float = 0.0
const DEBRIS_ROCK_CAPACITY: int = 128
const DEBRIS_GRIT_CAPACITY: int = 144
const DEBRIS_SAFETY_TIMEOUT_SECONDS: float = 6.0
# Walking contacts are restrained compared with authored attack impacts.
# Eight independent pairs preserve both diagonals' puffs in world space.
const WALK_PUFF_POOL_SIZE: int = 8
const WALK_CORE_PARTICLES: int = 16
const WALK_FINE_PARTICLES: int = 14
const WALK_GRIT_PARTICLES: int = 5

var dust_sprite_mesh: QuadMesh
var dense_soil_sprite_mesh: QuadMesh
var stomp_core: CPUParticles3D
var stomp_dust: CPUParticles3D
var stomp_ground: CPUParticles3D
var stomp_fines: CPUParticles3D
var stomp_chunks: CPUParticles3D
var stomp_grit: CPUParticles3D
# Dedicated one-shot BODY collapse profiles. Do not restart live stomp dust.
var body_fall_emitters: Array[CPUParticles3D] = []
var body_fall_burst_count: int = 0
var last_body_fall_fx_origin: Vector3 = Vector3.ZERO
var kick_dust: CPUParticles3D
var kick_forward_dust: CPUParticles3D
var kick_trailing_dust: CPUParticles3D
var kick_chunks: CPUParticles3D
var kick_grit: CPUParticles3D
var sweep_dust: CPUParticles3D
var sweep_dust_emitters: Array[CPUParticles3D] = []
# Source-clip foot positions are sampled before an attack and stored in
# boss local space. The runtime renderer only replays time-keyed points.
var prebaked_sweep_tracks: Dictionary = {}
var prebaked_sweep_owner: Node3D
var prebaked_sweep_started: bool = false
var prebaked_sweep_next_index: int = 0
var prebaked_sweep_world_transform: Transform3D = Transform3D.IDENTITY
var prebaked_sweep_anchor_offset: Vector3 = Vector3.ZERO
var prebaked_sweep_last_point: Vector3 = Vector3.ZERO
var prebaked_sweep_emissions: int = 0
var sweep_emitter_cursor: int = 0
# Never restart an emitter until EVERY particle from its previous burst
# has finished its complete fade; this stops popping, teleporting and
# missed one_shot cycles on real Android devices.
var sweep_emitter_last_burst: Array[float] = []
var sweep_fx_clock_seconds: float = 0.0
var sweep_reuse_while_alive: int = 0
var sweep_dropped_bursts: int = 0
var sweep_discontinuities: int = 0
var sweep_wait_stable_frames: int = 0
var sweep_last_track_origin: Vector3 = Vector3.ZERO
var sweep_last_raw_track_origin: Vector3 = Vector3.ZERO
var sweep_track_valid: bool = false
var sweep_burst_count: int = 0
var last_sweep_fx_origin: Vector3 = Vector3.ZERO
var sweep_chunks: CPUParticles3D
var sweep_elapsed: float = 0.0
var sweep_active: bool = false
var kicked_this_attack: bool = false
var kick_last_direction: Vector3 = Vector3.ZERO
var r5_kick_release_toe: Vector3 = Vector3.INF
var sweep_last_direction: Vector3 = Vector3.ZERO
var stomped_this_attack: bool = false
var last_kind: String = ""
var rock_debris_renderer: MultiMeshInstance3D
var grit_debris_renderer: MultiMeshInstance3D
var rock_debris: Array[Dictionary] = []
var grit_debris: Array[Dictionary] = []
var walk_cloud_slots: Array[Dictionary] = []
var walk_grit: CPUParticles3D
var walk_cloud_cursor: int = 0
var walk_fx_clock_seconds: float = 0.0
var walk_burst_count: int = 0
var last_walk_fx_origin: Vector3 = Vector3.ZERO
var debris_rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Generated ONCE at startup; 96^2 RGBA8 pixels (~36 KiB).
## Soft feathered outline, turbulent internal opacity and uneven rim
## replace the former solid low-poly sphere "popcorn" dust blobs.
## A single sprite material is shared by every fog emitter.
func _build_dust_sprite() -> void:
    var noise := FastNoiseLite.new()
    noise.seed = 46512
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    noise.fractal_octaves = 3
    noise.frequency = 0.048
    var atlas: Image = Image.create(
        DUST_SPRITE_SIZE, DUST_SPRITE_SIZE, false, Image.FORMAT_RGBA8)
    # Independent high-density, jagged soil-cloud texture. It has a
    # more compact/opaque body than the airy powder sprite.
    var dense_atlas: Image = Image.create(
        DUST_SPRITE_SIZE, DUST_SPRITE_SIZE, false, Image.FORMAT_RGBA8)
    var radius_denominator: float = float(DUST_SPRITE_SIZE) * 0.5
    for y in range(DUST_SPRITE_SIZE):
        for x in range(DUST_SPRITE_SIZE):
            var uv: Vector2 = Vector2(
                (float(x) + 0.5 - radius_denominator)
                    / radius_denominator,
                (float(y) + 0.5 - radius_denominator)
                    / radius_denominator)
            var distance: float = uv.length()
            var turbulence: float = noise.get_noise_2d(
                float(x), float(y))
            var fine: float = noise.get_noise_2d(
                float(x) + 180.0, float(y) + 273.0)
            var edge_radius: float = 0.79 + turbulence * 0.18
            var feather: float = clampf(
                (edge_radius - distance) / 0.38, 0.0, 1.0)
            feather = feather * feather * (3.0 - 2.0 * feather)
            var heart: float = clampf(1.0 - distance, 0.0, 1.0)
            var density: float = clampf(
                0.72 + turbulence * 0.22 + fine * 0.18,
                0.25, 1.0)
            var opacity: float = feather * density * (
                0.30 + 0.46 * heart)
            var tone: float = clampf(
                0.90 + turbulence * 0.055 + fine * 0.04,
                0.74, 0.99)
            atlas.set_pixel(x, y, Color(
                tone, tone, tone, opacity))
            var clumps: float = noise.get_noise_2d(
                float(x) + 319.0, float(y) + 178.0)
            var coarse_rim: float = 0.77 + clumps * 0.19
            var coarse_feather: float = clampf(
                (coarse_rim - distance) / 0.23, 0.0, 1.0)
            coarse_feather = coarse_feather * coarse_feather * (
                3.0 - 2.0 * coarse_feather)
            var coarse_density: float = clampf(
                0.86 + clumps * 0.21 + fine * 0.15,
                0.49, 1.0)
            var coarse_opacity: float = coarse_feather * (
                0.73 + heart * 0.22) * coarse_density
            var coarse_tone: float = clampf(
                0.83 + clumps * 0.14 + fine * 0.04,
                0.64, 0.98)
            dense_atlas.set_pixel(x, y, Color(
                coarse_tone, coarse_tone,
                coarse_tone, coarse_opacity))
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    material.vertex_color_use_as_albedo = true
    material.albedo_color = Color.WHITE
    material.albedo_texture = ImageTexture.create_from_image(atlas)
    material.render_priority = RENDER_ORDER.DEPTH_TESTED_EMISSIVE
    dust_sprite_mesh = QuadMesh.new()
    dust_sprite_mesh.size = Vector2(0.78, 0.78)
    dust_sprite_mesh.material = material
    var dense_material: StandardMaterial3D = (
        material.duplicate() as StandardMaterial3D)
    dense_material.albedo_texture = ImageTexture.create_from_image(
        dense_atlas)
    dense_soil_sprite_mesh = QuadMesh.new()
    dense_soil_sprite_mesh.size = Vector2(0.90, 0.90)
    dense_soil_sprite_mesh.material = dense_material


## The alpha fade is on per-particle vertex color. The shared
## StandardMaterial3D must opt into vertex color for this to render.
func _make_dust_fade() -> Gradient:
    var ramp := Gradient.new()
    # Continuous fade: the cloud forms at impact, retains opacity
    # briefly, then loses density gradually while its sprite expands.
    # No sharp 10%-age opacity jump and no last-frame popping.
    ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.80))
    ramp.add_point(0.12, Color(1.0, 1.0, 1.0, 0.94))
    ramp.add_point(0.34, Color(1.0, 1.0, 1.0, 0.80))
    ramp.add_point(0.58, Color(1.0, 1.0, 1.0, 0.55))
    ramp.add_point(0.80, Color(1.0, 1.0, 1.0, 0.24))
    ramp.add_point(0.94, Color(1.0, 1.0, 1.0, 0.06))
    ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
    return ramp


func _make_dust_scale() -> Curve:
    var growing := Curve.new()
    # Size grows across the entire lifespan instead of suddenly
    # ballooning in the first third of the emission.
    growing.add_point(Vector2(0.0, 0.36))
    growing.add_point(Vector2(0.28, 0.53))
    growing.add_point(Vector2(0.58, 0.74))
    growing.add_point(Vector2(0.83, 0.91))
    growing.add_point(Vector2(1.0, 1.0))
    return growing


func _make_particles(name: String, dust: bool,
        one_shot: bool, count: int,
        substance: String = "") -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.name = name
    p.one_shot = one_shot
    p.emitting = false
    # Stagger the particles slightly, so impacts are not a rigid
    # single-frame wall. Never emit continuously for a stomp.
    p.local_coords = false
    p.explosiveness = 0.91 if one_shot else 0.0
    p.amount = count
    p.lifetime = 0.98 if dust else 0.74
    p.direction = Vector3.UP
    p.spread = 58.0 if dust else 45.0
    p.gravity = Vector3(0.0, -0.60, 0.0) if dust else Vector3(0.0, -8.0, 0.0)
    p.initial_velocity_min = 0.8 if dust else 2.0
    p.initial_velocity_max = 2.5 if dust else 4.2
    p.color = DUST_COLOR if dust else EARTH_COLOR
    if dust:
        p.mesh = (dense_soil_sprite_mesh
            if substance == "soil" else dust_sprite_mesh)
        p.color_ramp = _make_dust_fade()
        p.scale_amount_curve = _make_dust_scale()
        p.scale_amount_min = 0.80
        p.scale_amount_max = 1.65
        p.damping_min = 0.2
        p.damping_max = 0.7
        p.angular_velocity_min = -28.0
        p.angular_velocity_max = 28.0
    else:
        var pebble := BoxMesh.new()
        pebble.size = (
            Vector3(0.030, 0.022, 0.038)
            if substance == "grit"
            else Vector3(0.10, 0.065, 0.088))
        var stone := StandardMaterial3D.new()
        stone.albedo_color = (
            Color(0.67, 0.67, 0.67, 1.0)
            if substance == "grit"
            else Color(0.36, 0.36, 0.36, 1.0))
        pebble.material = stone
        p.mesh = pebble
        p.scale_amount_min = 0.45
        p.scale_amount_max = 1.40
        p.angular_velocity_min = -210.0
        p.angular_velocity_max = 210.0
    add_child(p)
    return p


## Faster, narrower launch is applied ONCE when emitters are
## constructed (not every strike). Lower gravity/damping preserves
## straight paths through the visible plume before particles settle.
func _configure_fast_linear_ejection(p: CPUParticles3D) -> void:
    p.initial_velocity_min *= DUST_EJECTION_SPEED_MULTIPLIER
    p.initial_velocity_max *= DUST_EJECTION_SPEED_MULTIPLIER
    p.spread = clampf(p.spread
        * DUST_EJECTION_SPREAD_MULTIPLIER, 5.0, 32.0)
    p.gravity *= DUST_EJECTION_GRAVITY_MULTIPLIER
    if p.mesh == dust_sprite_mesh or (
            p.mesh == dense_soil_sprite_mesh):
        # Fast initial v467 blast, then a gentle drifting cloud.
        # Heavier particles (rocks) use separate ground physics.
        p.damping_min = 1.10
        p.damping_max = 1.85
    if p.one_shot:
        p.explosiveness = 0.98


## Two pooled MultiMesh draw calls for genuine ground-sensitive rock
## fragments. This GL Compatibility-safe implementation is distinct
## from the soft CPUParticles3D smoke: CPU particles have no floor
## collision events, so their pebbles previously remained visible
## below the floor until their arbitrary lifetime expired.
func _make_debris_renderer(
        title: String, mesh: Mesh, capacity: int) -> MultiMeshInstance3D:
    var instances := MultiMesh.new()
    instances.transform_format = MultiMesh.TRANSFORM_3D
    instances.mesh = mesh
    instances.instance_count = capacity
    instances.visible_instance_count = 0
    # Conservative shared bounds for the training arena. Instances
    # are WORLD-space: no following a moving boss after launch.
    instances.custom_aabb = AABB(
        Vector3(-90.0, -5.0, -90.0),
        Vector3(180.0, 55.0, 180.0))
    var renderer := MultiMeshInstance3D.new()
    renderer.name = title
    renderer.multimesh = instances
    renderer.top_level = true
    add_child(renderer)
    renderer.global_transform = Transform3D.IDENTITY
    return renderer


func _spawn_ground_debris(
        emitter: CPUParticles3D, origin: Vector3,
        direction: Vector3) -> void:
    var fine: bool = (
        emitter == stomp_grit or emitter == kick_grit
        or emitter == walk_grit or (body_fall_emitters.size() == 6
            and emitter == body_fall_emitters[5]))
    var records: Array[Dictionary] = (
        grit_debris if fine else rock_debris)
    var cap: int = (
        DEBRIS_GRIT_CAPACITY if fine else DEBRIS_ROCK_CAPACITY)
    var heading: Vector3 = direction.normalized()
    if heading.length_squared() <= 0.0001:
        heading = Vector3.UP
    var tangent: Vector3 = heading.cross(Vector3.UP)
    if tangent.length_squared() <= 0.0001:
        tangent = Vector3.RIGHT
    tangent = tangent.normalized()
    var binormal: Vector3 = heading.cross(tangent).normalized()
    var max_cone: float = tan(
        deg_to_rad(clampf(emitter.spread, 0.0, 60.0)))
    var half_size: Vector3 = emitter.mesh.get_aabb().size * 0.5
    var box: Vector3 = emitter.emission_box_extents
    for i in range(emitter.amount):
        # Oldest pieces may be culled if many sweeps happen in one
        # second; every visible piece still disappears on contact.
        if records.size() >= cap:
            records.remove_at(0)
        var angle: float = debris_rng.randf_range(-PI, PI)
        var opening: float = sqrt(debris_rng.randf()) * max_cone
        var deviation: Vector3 = (
            tangent * cos(angle) + binormal * sin(angle))
        var flight: Vector3 = (
            heading + deviation * opening).normalized()
        # Horizontal flicks retain a small positive lift so their
        # leading pebbles have time to fly before falling.
        flight.y = maxf(flight.y, 0.12)
        flight = flight.normalized()
        var speed: float = debris_rng.randf_range(
            emitter.initial_velocity_min,
            emitter.initial_velocity_max)
        var size: float = debris_rng.randf_range(
            emitter.scale_amount_min, emitter.scale_amount_max)
        var pos: Vector3 = origin
        if emitter.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX:
            pos += Vector3(
                debris_rng.randf_range(-minf(box.x, 0.65),
                    minf(box.x, 0.65)),
                0.0,
                debris_rng.randf_range(-minf(box.z, 0.65),
                    minf(box.z, 0.65)))
        # Rotating boxes can have a taller WORLD extent than their
        # upright local Y half-size. Spawn outside the floor even at
        # their widest orientation, then remove on descent contact.
        pos.y = maxf(pos.y,
            DEBRIS_FLOOR_Y + half_size.length() * size + 0.006)
        var axis: Vector3 = Vector3(
            debris_rng.randf_range(-1.0, 1.0),
            debris_rng.randf_range(-1.0, 1.0),
            debris_rng.randf_range(-1.0, 1.0)).normalized()
        if axis.length_squared() <= 0.0001:
            axis = Vector3.RIGHT
        records.append({
            "position": pos,
            "velocity": flight * speed,
            "gravity": emitter.gravity,
            "rotation": Quaternion(axis,
                debris_rng.randf_range(-PI, PI)),
            "spin_axis": axis,
            "spin_speed": debris_rng.randf_range(-7.0, 7.0),
            "size": size,
            "half_box": half_size,
            "age": 0.0
        })


## Integrate the ballistic arc and remove a pebble in the FIRST
## render frame its true rotated box underside contacts Y=0.
## This includes the small grit and the fragments from sweeping.
func _advance_ground_debris(
        records: Array[Dictionary],
        renderer: MultiMeshInstance3D, delta: float) -> void:
    if renderer == null:
        return
    var dt: float = clampf(delta, 0.0, 0.10)
    for i in range(records.size() - 1, -1, -1):
        var record: Dictionary = records[i]
        var velocity: Vector3 = record["velocity"]
        var gravity: Vector3 = record["gravity"]
        var pos: Vector3 = record["position"]
        var next_velocity: Vector3 = velocity + gravity * dt
        var next_pos: Vector3 = (
            pos + velocity * dt + gravity * (0.5 * dt * dt))
        var rotation: Quaternion = record["rotation"]
        var axis: Vector3 = record["spin_axis"]
        var angular: float = float(record["spin_speed"])
        var next_rotation: Quaternion = (
            Quaternion(axis, angular * dt) * rotation).normalized()
        var scale: float = float(record["size"])
        var basis: Basis = Basis(next_rotation).scaled(
            Vector3.ONE * scale)
        var half_box: Vector3 = record["half_box"]
        var bottom_radius: float = (
            absf(basis.x.y) * half_box.x
            + absf(basis.y.y) * half_box.y
            + absf(basis.z.y) * half_box.z)
        var next_age: float = float(record["age"]) + dt
        if (next_velocity.y <= 0.0 and (
                next_pos.y - bottom_radius <= DEBRIS_FLOOR_Y)) or (
                next_age >= DEBRIS_SAFETY_TIMEOUT_SECONDS):
            records.remove_at(i)
            continue
        record["velocity"] = next_velocity
        record["position"] = next_pos
        record["rotation"] = next_rotation
        record["age"] = next_age
        records[i] = record
    var multi: MultiMesh = renderer.multimesh
    for i in range(records.size()):
        var record: Dictionary = records[i]
        var scale: float = float(record["size"])
        var rotation: Quaternion = record["rotation"]
        multi.set_instance_transform(i, Transform3D(
            Basis(rotation).scaled(Vector3.ONE * scale),
            record["position"]))
    multi.visible_instance_count = records.size()


func _process(delta: float) -> void:
    walk_fx_clock_seconds += maxf(delta, 0.0)
    _advance_ground_debris(rock_debris, rock_debris_renderer, delta)
    _advance_ground_debris(grit_debris, grit_debris_renderer, delta)


func _ready() -> void:
    debris_rng.randomize()
    _build_dust_sprite()
    # Dense brown SOIL, translucent pale POWDER, lateral SAND,
    # slowly suspended fines, big rocks and tiny fast grit each
    # carry a different silhouette, tone, size, speed and gravity.
    stomp_core = _make_particles(
        "StompCompactSoil", true, true, DENSE_SOIL_PARTICLES, "soil")
    stomp_core.color = Color(0.42, 0.42, 0.42, 0.97)
    stomp_core.spread = 39.0
    stomp_core.initial_velocity_min = 0.75
    stomp_core.initial_velocity_max = 2.20
    stomp_core.gravity = Vector3(0.0, -0.48, 0.0)
    stomp_core.lifetime = 1.42
    stomp_core.scale_amount_min = 1.12
    stomp_core.scale_amount_max = 2.08

    stomp_dust = _make_particles(
        "StompRisingPowder", true, true, RISING_POWDER_PARTICLES)
    stomp_dust.color = Color(0.75, 0.75, 0.75, 0.85)
    stomp_dust.spread = 31.0
    stomp_dust.initial_velocity_min = 2.15
    stomp_dust.initial_velocity_max = 4.90
    stomp_dust.gravity = Vector3(0.0, -0.62, 0.0)
    stomp_dust.lifetime = 1.88
    stomp_dust.scale_amount_min = 0.72
    stomp_dust.scale_amount_max = 1.60

    stomp_ground = _make_particles(
        "StompRollingSand", true, true, ROLLING_SAND_PARTICLES,
        "soil")
    stomp_ground.color = Color(0.56, 0.56, 0.56, 0.89)
    stomp_ground.spread = 79.0
    stomp_ground.initial_velocity_min = 0.42
    stomp_ground.initial_velocity_max = 1.55
    stomp_ground.gravity = Vector3(0.0, -0.91, 0.0)
    stomp_ground.lifetime = 1.42
    stomp_ground.scale_amount_min = 0.65
    stomp_ground.scale_amount_max = 1.45

    stomp_fines = _make_particles(
        "StompSuspendedFines", true, true, FLOATING_FINES_PARTICLES)
    stomp_fines.color = Color(0.86, 0.86, 0.86, 0.56)
    stomp_fines.spread = 49.0
    stomp_fines.initial_velocity_min = 0.60
    stomp_fines.initial_velocity_max = 2.35
    stomp_fines.gravity = Vector3(0.0, -0.20, 0.0)
    stomp_fines.lifetime = 2.40
    stomp_fines.scale_amount_min = 0.38
    stomp_fines.scale_amount_max = 1.04

    stomp_chunks = _make_particles(
        "StompDarkRockFragments", false, true,
        ROCK_CHUNKS_PARTICLES)
    stomp_chunks.spread = 43.0
    stomp_chunks.initial_velocity_min = 2.10
    stomp_chunks.initial_velocity_max = 4.80
    stomp_chunks.gravity = Vector3(0.0, -9.2, 0.0)
    stomp_chunks.lifetime = 0.79
    stomp_chunks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX

    stomp_grit = _make_particles(
        "StompFlyingSandGrit", false, true,
        FLYING_GRIT_PARTICLES, "grit")
    stomp_grit.spread = 62.0
    stomp_grit.initial_velocity_min = 2.80
    stomp_grit.initial_velocity_max = 5.60
    stomp_grit.gravity = Vector3(0.0, -11.3, 0.0)
    stomp_grit.lifetime = 0.55
    stomp_grit.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX

    # Kick/flick: five distinct directionally ejected layers.
    kick_forward_dust = _make_particles(
        "KickForwardSoilJet", true, true, 48, "soil")
    kick_forward_dust.color = Color(0.38, 0.38, 0.38, 0.98)
    kick_forward_dust.spread = 18.0
    kick_forward_dust.initial_velocity_min = 3.5
    kick_forward_dust.initial_velocity_max = 6.0
    kick_forward_dust.gravity = Vector3(0.0, -1.0, 0.0)
    kick_forward_dust.lifetime = 1.48
    kick_forward_dust.scale_amount_min = 0.75
    kick_forward_dust.scale_amount_max = 1.72

    kick_dust = _make_particles(
        "KickFineForwardPowder", true, true, 56)
    kick_dust.color = Color(0.78, 0.78, 0.78, 0.84)
    kick_dust.spread = 25.0
    kick_dust.initial_velocity_min = 2.5
    kick_dust.initial_velocity_max = 5.0
    kick_dust.gravity = Vector3(0.0, -0.50, 0.0)
    kick_dust.lifetime = 1.95
    kick_dust.scale_amount_min = 0.65
    kick_dust.scale_amount_max = 1.44

    kick_trailing_dust = _make_particles(
        "KickBackwardResidualDust", true, true, 32, "soil")
    kick_trailing_dust.color = Color(0.53, 0.53, 0.53, 0.78)
    kick_trailing_dust.spread = 57.0
    kick_trailing_dust.initial_velocity_min = 0.45
    kick_trailing_dust.initial_velocity_max = 1.55
    kick_trailing_dust.gravity = Vector3(0.0, -0.95, 0.0)
    kick_trailing_dust.lifetime = 1.38
    kick_trailing_dust.scale_amount_min = 0.68
    kick_trailing_dust.scale_amount_max = 1.19

    kick_chunks = _make_particles(
        "KickForwardRockFragments", false, true, 22)
    kick_chunks.spread = 17.0
    kick_chunks.initial_velocity_min = 3.55
    kick_chunks.initial_velocity_max = 6.45
    kick_chunks.gravity = Vector3(0.0, -9.4, 0.0)
    kick_chunks.lifetime = 0.80
    kick_chunks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX

    kick_grit = _make_particles(
        "KickDirectionalFineGrit", false, true, 34, "grit")
    kick_grit.spread = 15.0
    kick_grit.initial_velocity_min = 4.00
    kick_grit.initial_velocity_max = 6.90
    kick_grit.gravity = Vector3(0.0, -11.0, 0.0)
    kick_grit.lifetime = 0.59
    kick_grit.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX

    sweep_dust = _make_particles(
        "SweepDustTrail", true, true, SWEEP_CLOUD_PARTICLES)
    sweep_dust.color = Color(0.67, 0.67, 0.67, 0.73)
    # The sweep should fling powder along the dragging toe, not
    # release slow smoke vertically from the swept track.
    sweep_dust.initial_velocity_min = 0.95
    sweep_dust.initial_velocity_max = 1.80
    sweep_dust.spread = 28.0
    sweep_dust.lifetime = 1.12
    sweep_dust.scale_amount_min = 0.68
    sweep_dust.scale_amount_max = 1.26
    sweep_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    sweep_dust.emission_box_extents = Vector3(0.16, 0.015, 0.16)
    sweep_chunks = _make_particles(
        "SweepScatteredEarth", false, true, 10)
    # One-time shared tuning: stomp jets rise quickly, kick jets shoot
    # straight forward, and sweep debris travels along the foot stroke.
    for emitter in [stomp_core, stomp_dust, stomp_ground, stomp_fines,
            stomp_chunks, stomp_grit, kick_forward_dust, kick_dust,
            kick_trailing_dust, kick_chunks, kick_grit,
            sweep_dust, sweep_chunks]:
        _configure_fast_linear_ejection(emitter as CPUParticles3D)
    # Six independent emitter nodes reuse the already-built stomp sprites,
    # fade curves and gravity. Increased counts cover a chassis footprint,
    # while one-shot/world-space particles fade without following the boss.
    for profile in [stomp_core, stomp_dust, stomp_ground, stomp_fines,
            stomp_chunks, stomp_grit]:
        var layer: CPUParticles3D = (
            (profile as CPUParticles3D).duplicate() as CPUParticles3D)
        layer.name = "BodyFall" + (profile as CPUParticles3D).name
        layer.amount = roundi(float(profile.amount) * 1.6)
        layer.emitting = false
        add_child(layer)
        body_fall_emitters.append(layer)
    rock_debris_renderer = _make_debris_renderer(
        "RockDebrisAtGround", stomp_chunks.mesh,
        DEBRIS_ROCK_CAPACITY)
    grit_debris_renderer = _make_debris_renderer(
        "GritDebrisAtGround", stomp_grit.mesh,
        DEBRIS_GRIT_CAPACITY)
    # Independent world-space one-shot emitters keep the FULL previous
    # sweep trail visible. Moving a single continuous emitter left only
    # disconnected particles at the foot and far from its real path.
    sweep_dust_emitters.append(sweep_dust)
    sweep_emitter_last_burst.append(-INF)
    for i in range(1, SWEEP_CLOUD_POOL_SIZE):
        var puff: CPUParticles3D = _make_particles(
            "SweepTrailPuff" + str(i), true, true,
            SWEEP_CLOUD_PARTICLES)
        puff.color = sweep_dust.color
        puff.spread = 28.0
        puff.initial_velocity_min = 0.95
        puff.initial_velocity_max = 1.80
        puff.gravity = sweep_dust.gravity / DUST_EJECTION_GRAVITY_MULTIPLIER
        puff.lifetime = 1.12
        puff.scale_amount_min = 0.68
        puff.scale_amount_max = 1.26
        puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        puff.emission_box_extents = Vector3(0.16, 0.015, 0.16)
        _configure_fast_linear_ejection(puff)
        sweep_dust_emitters.append(puff)
        sweep_emitter_last_burst.append(-INF)
    # The original CPU emitters remain the parameter profiles for the
    # ground-contact MultiMesh debris pools, never duplicate draw calls.
    # Two subtle, separate dust materials per planted toe: a low soil
    # ring followed by a short soft-powder plume. Pairs are pooled so
    # the simultaneous diagonal footsteps never steal each other's FX.
    for i in range(WALK_PUFF_POOL_SIZE):
        var core: CPUParticles3D = _make_particles(
            "WalkLowSoil" + str(i), true, true,
            WALK_CORE_PARTICLES, "soil")
        core.color = Color(0.52, 0.52, 0.52, 0.68)
        core.spread = 78.0
        core.initial_velocity_min = 0.24
        core.initial_velocity_max = 0.90
        core.gravity = Vector3(0.0, -0.78, 0.0)
        core.lifetime = 0.78
        core.scale_amount_min = 0.48
        core.scale_amount_max = 0.98
        core.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        var fines: CPUParticles3D = _make_particles(
            "WalkSoftPowder" + str(i), true, true,
            WALK_FINE_PARTICLES)
        fines.color = Color(0.76, 0.76, 0.76, 0.52)
        fines.spread = 51.0
        fines.initial_velocity_min = 0.48
        fines.initial_velocity_max = 1.38
        fines.gravity = Vector3(0.0, -0.43, 0.0)
        fines.lifetime = 1.06
        fines.scale_amount_min = 0.38
        fines.scale_amount_max = 0.87
        fines.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        walk_cloud_slots.append({
            "core": core, "fines": fines, "last_time": -INF
        })
    # A debris-only profile reuses the existing contact-aware grit
    # MultiMesh, avoiding extra CPU stone particles or draw calls.
    walk_grit = _make_particles(
        "WalkGroundGritProfile", false, true,
        WALK_GRIT_PARTICLES, "grit")
    walk_grit.spread = 50.0
    walk_grit.initial_velocity_min = 1.10
    walk_grit.initial_velocity_max = 2.40
    walk_grit.gravity = Vector3(0.0, -10.0, 0.0)
    walk_grit.scale_amount_min = 0.45
    walk_grit.scale_amount_max = 0.80
    walk_grit.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX


func _burst(p: CPUParticles3D, point: Vector3,
        direction: Vector3) -> void:
    if p.mesh is BoxMesh:
        # Avoid double rendering: CPU emitters cannot delete their
        # individual fragments at the exact ground-contact instant.
        _spawn_ground_debris(p, point, direction)
        return
    # All effect inputs are WORLD positions from the real post-IK toe.
    # Emitters have local_coords=false: released particles must not move
    # with the boss or the next foot pose.
    # World contact is a floor XZ coordinate, but a BILLBOARD quad is
    # centered vertically on the emitter. Starting it at Y=.025 puts
    # half the grey sprite behind the floor's depth buffer: it flickers
    # or disappears as its size changes. Lift only SOFT cloud centers,
    # leaving rock/grit origin and ground impact physics untouched.
    var sprite_center_height: float = (
        0.22 if p.mesh is QuadMesh else 0.025)
    p.global_position = Vector3(
        point.x, maxf(point.y, sprite_center_height), point.z)
    p.direction = direction.normalized()
    p.restart()
    p.emitting = true


## Visual-only event for a real stepping -> planted transition.
## Each burst is assigned a fresh world-space slot so the second foot
## of a diagonal pair cannot teleport the first foot's cloud.
func emit_footstep(point: Vector3,
        half_extents: Vector2 = Vector2(0.20, 0.20)) -> bool:
    if walk_cloud_slots.is_empty() or walk_grit == null:
        return false
    var free_index: int = -1
    for attempt in range(walk_cloud_slots.size()):
        var index: int = (
            walk_cloud_cursor + attempt) % walk_cloud_slots.size()
        var slot: Dictionary = walk_cloud_slots[index]
        var core: CPUParticles3D = slot["core"]
        var fines: CPUParticles3D = slot["fines"]
        if (walk_fx_clock_seconds - float(slot["last_time"])
                >= maxf(core.lifetime, fines.lifetime) + 0.08):
            free_index = index
            break
    if free_index == -1:
        return false
    var selected: Dictionary = walk_cloud_slots[free_index]
    selected["last_time"] = walk_fx_clock_seconds
    walk_cloud_cursor = (free_index + 1) % walk_cloud_slots.size()
    var core: CPUParticles3D = selected["core"]
    var fines: CPUParticles3D = selected["fines"]
    var origin: Vector3 = Vector3(point.x, 0.04, point.z)
    var spread: Vector3 = Vector3(
        clampf(half_extents.x, 0.08, 0.28), 0.014,
        clampf(half_extents.y, 0.08, 0.28))
    core.emission_box_extents = spread * 0.90
    fines.emission_box_extents = spread * 0.76
    walk_grit.emission_box_extents = spread * 0.62
    _burst(core, origin, Vector3.UP)
    _burst(fines, origin, Vector3.UP)
    _burst(walk_grit, origin, Vector3.UP)
    walk_burst_count += 1
    last_walk_fx_origin = origin
    return true


func emit_stomp(point: Vector3,
        half_extents: Vector2 = Vector2(0.35, 0.35)) -> void:
    var origin := Vector3(point.x, 0.04, point.z)
    # The plume starts under the 1.5x foot-wide impact patch,
    # then rises into the air. Particle gravity brings it down later.
    var spread: Vector3 = Vector3(
        maxf(half_extents.x, 0.05), 0.03,
        maxf(half_extents.y, 0.05))
    # Dense core is tight, the high plume is moderately spread and
    # rolling dust covers the full foot-sized contact patch.
    for p in [stomp_core, stomp_dust, stomp_ground, stomp_fines]:
        p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    stomp_core.emission_box_extents = spread * 0.61
    stomp_dust.emission_box_extents = spread * 0.83
    stomp_ground.emission_box_extents = spread * 1.05
    stomp_fines.emission_box_extents = spread * 0.80
    stomp_chunks.emission_box_extents = spread * 0.63
    stomp_grit.emission_box_extents = spread * 0.90
    for p in [stomp_core, stomp_dust, stomp_ground, stomp_fines,
            stomp_chunks, stomp_grit]:
        _burst(p, origin, Vector3.UP)


## A broad six-layer pulse under the real chassis at first floor contact.
## half_extents must exceed the rendered BODY footprint, not the foot AABB.
func emit_body_fall(point: Vector3, half_extents: Vector2) -> void:
    if body_fall_emitters.size() != 6:
        return
    var origin := Vector3(point.x, 0.04, point.z)
    var spread := Vector3(
        maxf(half_extents.x, 0.50), 0.03,
        maxf(half_extents.y, 0.50))
    var coverage: Array[float] = [0.61, 0.83, 1.05, 0.80, 0.63, 0.90]
    for index in range(body_fall_emitters.size()):
        var layer: CPUParticles3D = body_fall_emitters[index]
        layer.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        layer.emission_box_extents = spread * coverage[index]
        _burst(layer, origin, Vector3.UP)
    body_fall_burst_count += 1
    last_body_fall_fx_origin = origin


func emit_kick(point: Vector3, outward: Vector3) -> void:
    var planar: Vector3 = Vector3(outward.x, 0.0, outward.z)
    if planar.length_squared() <= 0.000001:
        planar = Vector3.FORWARD
    var forward: Vector3 = planar.normalized()
    # The material jet is biased decisively along the actual flick
    # direction; rock/grit has a tighter cone and ballistic gravity.
    var soil_jet: Vector3 = (
        forward * 1.90 + Vector3.UP * 0.27).normalized()
    var powder_jet: Vector3 = (
        forward * 1.32 + Vector3.UP * 0.53).normalized()
    var debris_jet: Vector3 = (
        forward * 1.76 + Vector3.UP * 0.39).normalized()
    var residue: Vector3 = (
        -forward * 0.22 + Vector3.UP * 0.52).normalized()
    var origin: Vector3 = Vector3(point.x, 0.04, point.z)
    var ahead: Vector3 = origin + forward * 0.04
    # Dense directional blast starts across the ACTUAL grounded toe
    # contact patch instead of a detached distant jet.
    for emitter in [
            kick_forward_dust, kick_dust, kick_trailing_dust]:
        emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        emitter.emission_box_extents = Vector3(0.14, 0.02, 0.14)
    kick_chunks.emission_box_extents = Vector3(0.12, 0.02, 0.12)
    kick_grit.emission_box_extents = Vector3(0.12, 0.02, 0.12)
    _burst(kick_forward_dust, ahead, soil_jet)
    _burst(kick_dust, ahead, powder_jet)
    _burst(kick_chunks, ahead, debris_jet)
    _burst(kick_grit, ahead, debris_jet)
    _burst(kick_trailing_dust, origin, residue)


## A one-shot emitter cannot be restarted while any old particles
## remain on screen. Scan the pool for a finished slot instead of
## recycling a live cloud at a suddenly different foot position.
func _burst_safe_sweep_cloud(point: Vector3, flow: Vector3) -> bool:
    var count: int = sweep_dust_emitters.size()
    for trial in range(count):
        var index: int = (sweep_emitter_cursor + trial) % count
        var puff: CPUParticles3D = sweep_dust_emitters[index]
        var last: float = sweep_emitter_last_burst[index]
        if sweep_fx_clock_seconds - last < (
                puff.lifetime + SWEEP_REUSE_SAFETY_SECONDS):
            continue
        # The emitter is now fully finished; restarting it cannot
        # destroy visible dust from the previous source foot position.
        _burst(puff, point, flow)
        sweep_emitter_last_burst[index] = sweep_fx_clock_seconds
        sweep_emitter_cursor = (index + 1) % count
        return true
    sweep_dropped_bursts += 1
    return false


## Called once at fight setup, before any SWEEP FX. The tracks are
## an immutable 4-leg source-clip template. A clip is sampled at the
## precise first-ground scrape key, not from IK's jittering per-frame toe.
func configure_prebaked_sweeps(tracks: Dictionary, owner: Node3D) -> void:
    prebaked_sweep_tracks = tracks
    prebaked_sweep_owner = owner
    prebaked_sweep_started = false
    prebaked_sweep_next_index = 0


func _prebaked_world_at(
        track: Array, time: float) -> Vector3:
    var local: Vector3 = SWEEP_TRACK.interpolate_local(track, time)
    return prebaked_sweep_world_transform * local + (
        prebaked_sweep_anchor_offset)


## Plays a prepared SWEEP timeline in source keyframe time. The only
## live foot measurement is a SINGLE offset when the toe first
## reaches the ground. Every later puff has a precomputed position,
## avoiding emitter teleporting, short-lived contact loss and jitters.
func _advance_prebaked_sweep(
        frame: Dictionary, contact: Vector3,
        grounded: bool) -> void:
    var id: String = str(frame.get("id", ""))
    var track: Array = prebaked_sweep_tracks.get(id, [])
    if track.is_empty() or prebaked_sweep_owner == null:
        end_sweep()
        return
    var t: float = float(frame.get("authored_time", 0.0))
    # Visual ground-scrape trail uses its own original source-time
    # range, fully independent of v482's explicit front/rear damage
    # windows. Never shorten, extend or restart dirt due to hit timing.
    if not bool(frame.get("sweep_fx_window",
            frame.get("hit_window", false))) or (
            str(frame.get("phase", "")) != "strike"):
        end_sweep()
        return
    if not prebaked_sweep_started:
        # Snap the WHOLE static path to one genuine post-IK ground
        # contact. No future measurement can move this stored path.
        if not grounded:
            return
        prebaked_sweep_started = true
        prebaked_sweep_world_transform = (
            prebaked_sweep_owner.global_transform)
        # A tracked sweep is a rotated instance of the author's arc,
        # not the baked rest-facing arc. Lock the combined horizontal
        # BODY/shoulder yaw at first contact; the arc then remains
        # immutable for the whole grounded strike.
        var yaw: float = float(frame.get("sweep_aim_yaw", 0.0))
        prebaked_sweep_world_transform.basis = (
            Basis(Quaternion(Vector3.UP, yaw))
            * prebaked_sweep_world_transform.basis)
        prebaked_sweep_anchor_offset = Vector3.ZERO
        var predicted: Vector3 = _prebaked_world_at(track, t)
        prebaked_sweep_anchor_offset = Vector3(
            contact.x - predicted.x, 0.0,
            contact.z - predicted.z)
        prebaked_sweep_last_point = Vector3(
            contact.x, 0.055, contact.z)
        prebaked_sweep_next_index = 0
        while prebaked_sweep_next_index < track.size() and (
                float(track[prebaked_sweep_next_index]["time"])
                < t - 0.0005):
            prebaked_sweep_next_index += 1
        sweep_active = true
        # Guaranteed first contact puff in the first grounded frame,
        # even if physics did not land exactly on a baked sample key.
        var nearby: int = mini(prebaked_sweep_next_index,
            track.size() - 2)
        var next_point: Vector3 = _prebaked_world_at(
            track, float(track[nearby + 1]["time"]))
        var first_dir: Vector3 = next_point - contact
        first_dir.y = 0.0
        if first_dir.length_squared() <= 0.00001:
            first_dir = Vector3.RIGHT
        sweep_last_direction = first_dir.normalized()
        var initial_flow: Vector3 = (
            sweep_last_direction * 1.55 + Vector3.UP * 0.26).normalized()
        if _burst_safe_sweep_cloud(prebaked_sweep_last_point,
                initial_flow):
            _burst(sweep_chunks, prebaked_sweep_last_point, initial_flow)
            sweep_burst_count += 1
            prebaked_sweep_emissions += 1
            last_sweep_fx_origin = prebaked_sweep_last_point
    sweep_active = true
    # Deterministic schedule independent of FPS, ground-gate jitter
    # or whether SERA was hit. Multiple due samples are caught up.
    while prebaked_sweep_next_index < track.size() and (
            float(track[prebaked_sweep_next_index]["time"])
            <= t + 0.001):
        var row: Dictionary = track[prebaked_sweep_next_index]
        var sample: Vector3 = _prebaked_world_at(
            track, float(row["time"]))
        if bool(frame.get("sweep_player_tracked", false)):
            # The player-guided BODY/SHOULDER changes the entire
            # actual foot arc. A rigidly rotated unsteered source
            # curve can drift >1m. Keep its deterministic emission
            # timing but use the CURRENT post-IK toe position for
            # every new particle cloud. Clouds already spawned are
            # world-space and do not chase the limb.
            sample = contact
        sample.y = 0.055
        var travel: Vector3 = sample - prebaked_sweep_last_point
        travel.y = 0.0
        if travel.length_squared() >= 0.00001:
            sweep_last_direction = travel.normalized()
        var flow: Vector3 = (
            sweep_last_direction * 1.55 + Vector3.UP * 0.26).normalized()
        if _burst_safe_sweep_cloud(sample, flow):
            _burst(sweep_chunks, sample, flow)
            sweep_burst_count += 1
            prebaked_sweep_emissions += 1
            last_sweep_fx_origin = sample
        prebaked_sweep_last_point = sample
        prebaked_sweep_next_index += 1


func trace_sweep(point: Vector3, delta: float,
        stroke: Vector3 = Vector3.ZERO,
        time_already_advanced: bool = false,
        grounded_r5: bool = false) -> void:
    if not time_already_advanced:
        sweep_fx_clock_seconds += maxf(delta, 0.0)
    var raw_origin: Vector3 = Vector3(point.x, 0.055, point.z)
    var began: bool = not sweep_active
    sweep_active = true
    var origin: Vector3 = raw_origin
    var travel: Vector3 = Vector3(stroke.x, 0.0, stroke.z)
    if not sweep_track_valid:
        sweep_last_track_origin = origin
        sweep_last_raw_track_origin = raw_origin
        sweep_track_valid = true
    else:
        var limit: float = SWEEP_MAX_TRACK_STEP_METERS
        var anchor: Vector3 = sweep_last_track_origin
        if grounded_r5:
            anchor = sweep_last_raw_track_origin
            limit = maxf(limit, R5_SWEEP_TRACK_MARGIN_METERS
                + R5_SWEEP_TRACK_SPEED_LIMIT * clampf(delta, 0.0, 0.05))
        var delta_foot: Vector3 = raw_origin - anchor
        sweep_last_raw_track_origin = raw_origin
        if delta_foot.length() > limit:
            # A sudden IK/anchor discontinuity is NOT a ground scrape.
            # Re-acquire the current toe without connecting it to the
            # previous puff or drawing a trail across empty floor.
            sweep_discontinuities += 1
            sweep_last_track_origin = raw_origin
            sweep_wait_stable_frames = 2
            sweep_elapsed = 0.0
            return
        # The weighted lowest-surface anchor already moves smoothly.
        # A one-pole filter removes remaining sub-frame contact jitter.
        origin = sweep_last_track_origin.lerp(raw_origin, 0.82)
        travel = origin - sweep_last_track_origin
        sweep_last_track_origin = origin
    if sweep_wait_stable_frames > 0:
        sweep_wait_stable_frames -= 1
        return
    if travel.length_squared() >= 0.0001:
        sweep_last_direction = travel.normalized()
    if sweep_last_direction.length_squared() < 0.0001:
        sweep_last_direction = Vector3.FORWARD
    var flow: Vector3 = (
        sweep_last_direction * 1.55 + Vector3.UP * 0.26).normalized()
    # Start at first grounded hit frame, then stamp the short first
    # scrape using deterministic source time (never wall-clock time).
    if began:
        sweep_elapsed = SWEEP_EMISSION_INTERVAL
    sweep_elapsed += clampf(delta, 0.0, 0.07)
    var bursts: int = mini(3,
        int(floor(sweep_elapsed / SWEEP_EMISSION_INTERVAL)))
    for i in range(bursts):
        sweep_elapsed -= SWEEP_EMISSION_INTERVAL
        var fraction: float = (
            float(bursts - i - 1) / float(maxi(bursts, 1)))
        var stamp: Vector3 = origin - travel * fraction
        if not _burst_safe_sweep_cloud(stamp, flow):
            continue
        # CPU-grounded gravel is kept in the same contact strip.
        _burst(sweep_chunks, stamp, flow)
        sweep_burst_count += 1
        last_sweep_fx_origin = stamp


func end_sweep() -> void:
    sweep_active = false
    prebaked_sweep_started = false
    prebaked_sweep_next_index = 0
    sweep_elapsed = 0.0
    sweep_track_valid = false
    sweep_wait_stable_frames = 0
    # Previous puffs remain fixed in WORLD coordinates and fade out
    # naturally. No emitter is reused until its own lifetime ends.

func reset() -> void:
    end_sweep()
    sweep_elapsed = 0.0
    sweep_emitter_cursor = 0
    prebaked_sweep_emissions = 0
    prebaked_sweep_started = false
    prebaked_sweep_next_index = 0
    prebaked_sweep_anchor_offset = Vector3.ZERO
    sweep_fx_clock_seconds = 0.0
    walk_fx_clock_seconds = 0.0
    walk_cloud_cursor = 0
    walk_burst_count = 0
    last_walk_fx_origin = Vector3.ZERO
    body_fall_burst_count = 0
    last_body_fall_fx_origin = Vector3.ZERO
    for slot in walk_cloud_slots:
        slot["last_time"] = -INF
        (slot["core"] as CPUParticles3D).emitting = false
        (slot["fines"] as CPUParticles3D).emitting = false
    sweep_reuse_while_alive = 0
    sweep_dropped_bursts = 0
    sweep_discontinuities = 0
    sweep_track_valid = false
    sweep_last_track_origin = Vector3.ZERO
    sweep_emitter_last_burst.fill(-INF)
    sweep_burst_count = 0
    last_sweep_fx_origin = Vector3.ZERO
    kicked_this_attack = false
    kick_last_direction = Vector3.ZERO
    r5_kick_release_toe = Vector3.INF
    sweep_last_direction = Vector3.ZERO
    stomped_this_attack = false
    last_kind = ""
    rock_debris.clear()
    grit_debris.clear()
    if rock_debris_renderer != null:
        rock_debris_renderer.multimesh.visible_instance_count = 0
    if grit_debris_renderer != null:
        grit_debris_renderer.multimesh.visible_instance_count = 0
    for p in [stomp_core, stomp_dust, stomp_ground, stomp_fines,
            stomp_chunks, stomp_grit, kick_forward_dust, kick_dust,
            kick_trailing_dust, kick_chunks, kick_grit,
            sweep_dust, sweep_chunks]:
        if p != null:
            p.emitting = false
    for puff in sweep_dust_emitters:
        puff.emitting = false
    for layer in body_fall_emitters:
        layer.emitting = false


func advance_attack(frame: Dictionary, point: Vector3,
        previous_point: Vector3, delta: float,
        foot_grounded: bool = false,
        player_direction: Vector3 = Vector3.ZERO) -> void:
    sweep_fx_clock_seconds += maxf(delta, 0.0)
    var kind: String = str(frame.get("kind", ""))
    if kind != last_kind or frame.is_empty():
        end_sweep()
        kicked_this_attack = false
        kick_last_direction = Vector3.ZERO
        r5_kick_release_toe = Vector3.INF
        sweep_last_direction = Vector3.ZERO
        stomped_this_attack = false
        last_kind = kind
    if frame.is_empty():
        return
    var elapsed: float = float(frame.get("time", 0.0))
    var windup: float = float(frame.get("windup", 0.7))
    var strike: float = float(frame.get("strike", 1.0))
    var striking: bool = elapsed >= windup and elapsed <= windup + strike
    if kind == "stomp":
        # Stomp ring + both particle bursts are issued together by
        # _emit_bittaran_shockwave on its single real contact tick.
        pass
    elif kind == "kick" and frame.has("r5"):
        # The shoe leaves the floor above the grit: throw it from where the
        # thrust was let go, the way the toe then really travels.
        if not foot_grounded or kicked_this_attack:
            return
        if not r5_kick_release_toe.is_finite():
            r5_kick_release_toe = point
            return
        var released: Vector3 = point - r5_kick_release_toe
        released.y = 0.0
        if released.length_squared() < 0.0004:
            return
        emit_kick(r5_kick_release_toe, released)
        kicked_this_attack = true
    elif kind == "kick":
        var travel: Vector3 = point - previous_point
        travel.y = 0.0
        # Record the actual horizontal toe velocity during the STRIKE,
        # even just BEFORE the foot touches the ground. The foot can
        # momentarily stop on contact, so frame-local travel alone
        # often points nowhere or gives a visually incorrect direction.
        if striking and travel.length_squared() >= 0.0004:
            var travel_heading: Vector3 = travel.normalized()
            if kick_last_direction.length_squared() <= 0.0001:
                kick_last_direction = travel_heading
            else:
                var filtered: Vector3 = kick_last_direction.lerp(
                    travel_heading, 0.72)
                if filtered.length_squared() > 0.0001:
                    kick_last_direction = filtered.normalized()
                else:
                    kick_last_direction = travel_heading
        if striking and foot_grounded and not kicked_this_attack:
            # Emit ONCE on grounded contact; no dust when the attack
            # is swinging through the air. Give the contact a short
            # .06s grace period if the foot barely moves in that tick.
            if travel.length_squared() >= 0.0009 or (
                    elapsed >= windup + 0.06):
                var outward: Vector3 = kick_last_direction
                if outward.length_squared() <= 0.0001:
                    outward = Vector3(
                        player_direction.x, 0.0, player_direction.z)
                emit_kick(point, outward)
                kicked_this_attack = true
    elif kind == "sweep":
        if prebaked_sweep_tracks.has(str(frame.get("id", ""))):
            # Canonical 4-leg Blockbench source-time FX. No per-frame
            # foot tracking or contact flicker after the first contact.
            _advance_prebaked_sweep(frame, point, foot_grounded)
        elif striking and foot_grounded and bool(frame.get(
                "sweep_fx_window", frame.get("hit_window", false))):
            # Legacy fallback for standalone procedural/test drivers.
            var sweep_travel: Vector3 = point - previous_point
            sweep_travel.y = 0.0
            trace_sweep(point, delta, sweep_travel, true, frame.has("r5"))
        else:
            end_sweep()
