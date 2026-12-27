extends Node3D
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const LanceFx = preload("res://scripts/sera_lance_fx.gd")
const RapierFx = preload("res://scripts/sera_rapier_fx.gd")
## v85 SERA sword-effect method (3D volume + scatter particles).
## Restore proven-in-source v35 cutout/convex shell/particles, applying all 8
## frames to each of the three v84 hand-positioned Swordeffect plates.
## The 4-vertex Blockbench plate is ONLY an animated spatial reference;
## the actual rendered shape is alpha-clipped geometry, not a full rectangle.
## No 0.55m forward correction, billboarding, camera or sword tracking.
const WHITE_FRAMES = [
    preload("res://assets/v35_cutout_frames/white_0.png"),
    preload("res://assets/v35_cutout_frames/white_1.png"),
    preload("res://assets/v35_cutout_frames/white_2.png"),
    preload("res://assets/v35_cutout_frames/white_3.png"),
    preload("res://assets/v35_cutout_frames/white_4.png"),
    preload("res://assets/v35_cutout_frames/white_5.png"),
    preload("res://assets/v35_cutout_frames/white_6.png"),
    preload("res://assets/v35_cutout_frames/white_7.png")
]
const RED_FRAMES = [
    preload("res://assets/v35_cutout_frames/red_0.png"),
    preload("res://assets/v35_cutout_frames/red_1.png"),
    preload("res://assets/v35_cutout_frames/red_2.png"),
    preload("res://assets/v35_cutout_frames/red_3.png"),
    preload("res://assets/v35_cutout_frames/red_4.png"),
    preload("res://assets/v35_cutout_frames/red_5.png"),
    preload("res://assets/v35_cutout_frames/red_6.png"),
    preload("res://assets/v35_cutout_frames/red_7.png")
]
const VOLUME_PATH = "res://assets/slash_C_volume_geometry.json"
const CUTOUT_PATH = "res://assets/v35_cutout_tiles.json"
const START_TIME: float = 0.075
const END_TIME: float = 0.485
# Blockbench frame units. The first arc cannot precede the drawn blade.
# 1: draw/arm release at 3/24; 2: held wind-up ends at 5/24.
# Keep the shared atlas and use the blade's two actual sweep windows.
const KATANA_SWEEP_START := [3.0 / 24.0, 5.0 / 24.0]
const KATANA_SWEEP_END := [7.0 / 24.0, 8.0 / 24.0]
const KATANA_TAIL_SECONDS := 3.0 / 24.0
## 両手剣も片手剣と同じ絵・同じ作り。変えるのは大きさと色だけ。
## head は刃が弧の絵の1〜5枚目の先を通る時刻(秒)。board は、そのとき刃が通る弧へ絵を重ねる板(機体から見た置き場所)。
## chest と reach は板を合わせた時の胸の場所と、胸から刃先までの長さ。腕や剣の長さが違う分は、この比で大きさを変える。
const GREAT := [
    {"head": [0.278, 0.304, 0.318, 0.340, 0.370], "chest": Vector3(-0.0013, 1.4142, -0.1461), "reach": 2.467, "size": 1.578,
        "board": Transform3D(Vector3(-4.1214, -3.9479, -0.4964), Vector3(0.6517, -0.7129, 0.2589), Vector3(-1.5239, 0.8235, 6.1031), Vector3(-0.1713, 1.8123, -1.5099))},
    {"head": [0.476, 0.509, 0.528, 0.553, 0.576], "chest": Vector3(-0.0564, 1.3746, -0.1443), "reach": 2.299, "size": 1.547,
        "board": Transform3D(Vector3(5.3669, 0.7509, -1.4766), Vector3(-0.1406, 0.9900, -0.0074), Vector3(1.6128, 0.2740, 6.0012), Vector3(-0.3399, 1.5753, -1.1431))},
    {"head": [0.996, 1.044, 1.063, 1.084, 1.111], "chest": Vector3(-0.0094, 1.8596, -0.0921), "reach": 2.181, "size": 1.641,
        "board": Transform3D(Vector3(-0.8231, -3.5437, -4.7182), Vector3(0.9498, -0.3061, 0.0642), Vector3(-1.8514, -4.9044, 4.0066), Vector3(0.0660, 2.7648, -1.0064))},
]
const GREAT_COLOR := Color(0.70, 0.87, 1.0)
const GREAT_HEAD := [START_TIME, 0.105, 0.130, 0.165, 0.205] # 片手剣で1〜5枚目へ替わる時刻。5枚目で弧がつながり、この後は片手剣と同じ速さで消える
const MAX_PARTICLES: int = 32
const SIDE_LENGTH: float = 1.04 # Exact authored 16 Blockbench units * 0.065 meters; never autoscale.
@export_range(0.0, 1.0, 0.05) var flat_layer_opacity: float = 1.0
@export_range(0.0, 1.0, 0.05) var volume_opacity: float = 0.34
@export_range(0.0, 1.0, 0.05) var target_overlap_opacity: float = 0.58
@export_range(0, 120, 1) var particle_rate: int = 54
@export var show_lens: bool = true
@export var enable_target_fade: bool = true
var view_camera: Camera3D
var target_node: Node3D
var player_node: Node3D
var rig_node: Node3D
var lance_fx: Node3D
var rapier_fx: Node3D
var source_plane: MeshInstance3D
var effect_root: Node3D
var flat_mesh: MeshInstance3D
var lens_mesh: MeshInstance3D
var particles_mesh: MeshInstance3D
var flat_material: StandardMaterial3D
var lens_material: StandardMaterial3D
var particle_material: StandardMaterial3D
var cutout_tiles: Array = []
var volume_frames: Array = []
# One entry per picture, built while the battle loads: [points, uvs, indices,
# distinct points, which distinct point each vertex sits on].
var flat_shapes: Array[Array] = []
var lens_shapes: Array[Array] = []
var frame_emitters: Array = []
var sparks: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var katana_stage: int = -1
var great_stage: int = -1 # 両手剣の段。片手剣・刀は -1
var great_size: float = 1.0
var great_armed: bool = false # 次の振りを待っている
var great_loose: bool = false # 振り終えて、その場で消えていく間
var swing_running: bool = false
var last_clip_time: float = 0.0
var strike_trail_offset: float = 0.0
var last_frame: int = -1
var use_red_palette: bool = false
var emitter_remainder: float = 0.0

func attach_to_rig(rig_ref: Node3D) -> void:
    rig_node = rig_ref
    if rig_node == null:
        push_error("v85: no rig")
        return
    source_plane = rig_node.call("get_sword_effect_mesh") as MeshInstance3D
    if source_plane == null or source_plane.mesh == null:
        push_error("v85: authored Swordeffect not found")
        return
    # Honor the exact authored board: same parent bone, local transform and
    # 1.04-meter local UV extent; animations move the shared parent bone.
    source_plane.visible = false
    source_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    effect_root = Node3D.new()
    effect_root.name = "V85_3DSlash_AuthoredBoard_3Stage"
    # Treat every authored slash volume/arc/particle below this root as FX,
    # not as an opaque actor body mesh eligible for the 3px ink overlay.
    effect_root.set_meta("sera_no_view_edges", true)
    source_plane.get_parent().add_child(effect_root)
    effect_root.transform = source_plane.transform
    flat_mesh = MeshInstance3D.new()
    flat_mesh.name = "AlphaClippedMainArc"
    effect_root.add_child(flat_mesh)
    lens_mesh = MeshInstance3D.new()
    lens_mesh.name = "ConvexTwoSided3DArc"
    effect_root.add_child(lens_mesh)
    particles_mesh = MeshInstance3D.new()
    particles_mesh.name = "ScatteredSlashMicroParticles"
    effect_root.add_child(particles_mesh)
    flat_material = _make_material(RENDER_ORDER.SLASH_SURFACE, BaseMaterial3D.CULL_DISABLED, flat_layer_opacity)
    lens_material = _make_material(RENDER_ORDER.SLASH_VOLUME, BaseMaterial3D.CULL_FRONT, volume_opacity)
    particle_material = _make_material(RENDER_ORDER.SLASH_PARTICLES, BaseMaterial3D.CULL_DISABLED, 1.0)
    flat_mesh.material_override = flat_material
    lens_mesh.material_override = lens_material
    particles_mesh.material_override = particle_material
    for piece in [flat_mesh, lens_mesh, particles_mesh]:
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _load_geometry()
    rng.randomize()
    effect_root.visible = false
    lance_fx = LanceFx.new()
    lance_fx.name = "LanceThrustFX"
    add_child(lance_fx)
    lance_fx.setup(rig_node)
    rapier_fx = RapierFx.new()
    rapier_fx.name = "RapierFX"
    add_child(rapier_fx)
    rapier_fx.setup(rig_node)

func _lance_equipped() -> bool:
    return lance_fx != null and rig_node.call("get_equipment_selection", "weapon_r") == "LNC"

func _rapier_equipped() -> bool:
    return rapier_fx != null and rig_node.call("get_equipment_selection", "weapon_r") in ["RPA", "RPB", "RPC"]

func _make_material(priority: int, cull: int, opacity: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = cull
    mat.no_depth_test = true
    mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    mat.vertex_color_use_as_albedo = true
    mat.albedo_color = Color(1, 1, 1, opacity)
    mat.render_priority = priority
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    return mat

func _load_geometry() -> void:
    var raw_tiles: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTOUT_PATH))
    var raw_lens: Variant = JSON.parse_string(FileAccess.get_file_as_string(VOLUME_PATH))
    if raw_tiles is Dictionary:
        cutout_tiles = raw_tiles.get("frames", [])
    if raw_lens is Dictionary:
        volume_frames = raw_lens.get("frames", [])
    if cutout_tiles.size() != 8 or volume_frames.size() != 8:
        push_error("v85: expected 8 slash frame geometries")
        return
    for frame in volume_frames:
        frame_emitters.append(frame.get("emitters", []))
    for i in cutout_tiles.size():
        flat_shapes.append(_flat_shape(i))
        lens_shapes.append(_lens_shape(i))

func _texture(frame: int) -> Texture2D:
    return RED_FRAMES[frame] if use_red_palette else WHITE_FRAMES[frame]

func set_red_palette(enabled: bool) -> void:
    use_red_palette = enabled
    if last_frame >= 0:
        flat_material.albedo_texture = _texture(last_frame)
        lens_material.albedo_texture = _texture(last_frame)

func _set_player_foreground(enabled: bool) -> void:
    if rig_node != null and rig_node.has_method("set_slash_player_foreground"):
        rig_node.call("set_slash_player_foreground", enabled)

func begin_swing(clip_offset: float = 0.0, authored_katana_stage: int = -1) -> void:
    if _lance_equipped():
        stop_swing()
        lance_fx.begin()
        return
    if _rapier_equipped():
        stop_swing()
        rapier_fx.begin()
        return
    katana_stage = authored_katana_stage
    great_stage = -1
    great_loose = false
    if effect_root != null:
        effect_root.top_level = false
        # Both Katana clips carry their own authored Swordeffect bone pose.
        # A separate 180-degree correction fought the second clip's 75-degree
        # authored rotation and turned the arc onto the wrong diagonal.
        effect_root.transform = source_plane.transform
    strike_trail_offset = clip_offset
    swing_running = true
    last_clip_time = 0.0
    last_frame = -1
    sparks.clear()
    emitter_remainder = 0.0
    if effect_root != null: effect_root.visible = false
    _set_player_foreground(false)

func stop_swing() -> void:
    if lance_fx != null: lance_fx.stop()
    if rapier_fx != null: rapier_fx.stop()
    swing_running = false
    great_stage = -1
    great_armed = false
    great_loose = false
    sparks.clear()
    last_frame = -1
    emitter_remainder = 0.0
    _set_player_foreground(false)
    if effect_root != null: effect_root.visible = false
    if particles_mesh != null: particles_mesh.mesh = null

## 段の終わり。両手剣の弧は、その場に残って片手剣と同じ速さで消える。
func finish_swing() -> void:
    if great_stage >= 0 and swing_running:
        great_loose = true
    else:
        stop_swing()

## 両手剣の振り。seconds は段の中の時刻、tip は今の刃先。
func sample_great(stage: int, seconds: float, tip: Vector3) -> void:
    if effect_root == null or stage < 0 or stage >= GREAT.size():
        return
    var spec: Dictionary = GREAT[stage]
    var head: Array = spec["head"]
    if seconds < head[0]:
        great_armed = true
        return
    var actor := player_node.global_transform.orthonormalized()
    var chest := actor.affine_inverse() * (rig_node.get_node("Waist/Torso/Chest") as Node3D).global_position
    if great_armed:
        stop_swing()
        great_stage = stage
        great_size = clampf((actor.affine_inverse() * tip).distance_to(chest) / float(spec["reach"]), 0.7, 1.6)
        swing_running = true
        emitter_remainder = 0.0
        effect_root.top_level = true
    if great_stage != stage or great_loose:
        return
    var step := 0
    while step < 3 and seconds >= head[step + 1]:
        step += 1
    last_clip_time = lerpf(GREAT_HEAD[step], GREAT_HEAD[step + 1], inverse_lerp(head[step], head[step + 1], seconds)) \
        if seconds < head[4] else GREAT_HEAD[4] + seconds - head[4]
    var turn: Vector2 = rig_node.equipment_handler.strike_aim.turn
    var tilt := Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x)
    var board: Transform3D = spec["board"]
    effect_root.global_transform = actor * Transform3D(tilt.scaled(Vector3.ONE * great_size) * board.basis,
        chest + tilt * (board.origin - (spec["chest"] as Vector3)) * great_size)

func on_hit(_world_hit: Vector3) -> void:
    pass

func sample_swing(_base: Vector3, _tip: Vector3, clip_time: float, _delta: float) -> void:
    if _lance_equipped():
        lance_fx.sample(_base, _tip, _delta)
        return
    if _rapier_equipped():
        rapier_fx.sample(_base, _tip, _delta)
        return
    if swing_running:
        last_clip_time = maxf(0.0, clip_time - strike_trail_offset)
        if katana_stage in [0, 1]:
            var start: float = KATANA_SWEEP_START[katana_stage]
            var end: float = KATANA_SWEEP_END[katana_stage]
            if clip_time < start:
                last_clip_time = 0.0
            elif clip_time < end:
                # The atlas reaches its last frame as the authored blade
                # finishes crossing; the final image then fades on its own.
                last_clip_time = lerpf(START_TIME, 0.375, inverse_lerp(start, end, clip_time))
            else:
                last_clip_time = lerpf(0.375, END_TIME,
                    clampf((clip_time - end) / KATANA_TAIL_SECONDS, 0.0, 1.0))

func _frame_index(t: float) -> int:
    if t >= 0.375: return 7
    if t >= 0.315: return 6
    if t >= 0.255: return 5
    if t >= 0.205: return 4
    if t >= 0.165: return 3
    if t >= 0.130: return 2
    if t >= 0.105: return 1
    return 0

func advance(delta: float, paused_for_hit_stop: bool) -> void:
    if effect_root == null or flat_material == null:
        return
    # This assertion prevents future edits from accidentally restoring the board.
    lance_fx.advance(delta, paused_for_hit_stop)
    rapier_fx.advance(delta, paused_for_hit_stop)
    source_plane.visible = false
    if great_loose and not paused_for_hit_stop:
        last_clip_time += delta
    if not swing_running or last_clip_time < START_TIME or last_clip_time >= END_TIME:
        effect_root.visible = false
        _set_player_foreground(false)
        sparks.clear()
        particles_mesh.mesh = null
        return
    var frame: int = _frame_index(last_clip_time)
    if frame != last_frame:
        _show_frame(frame)
        last_frame = frame
    var tail := 1.0 - smoothstep(0.375, END_TIME, last_clip_time) if katana_stage in [0, 1] else 1.0
    var ink := GREAT_COLOR if great_stage >= 0 else Color.WHITE
    flat_material.albedo_color = Color(ink, flat_layer_opacity * tail)
    lens_material.albedo_color = Color(ink, volume_opacity * tail)
    particle_material.albedo_color = ink
    effect_root.visible = true
    lens_mesh.visible = show_lens
    _set_player_foreground(true)
    if not paused_for_hit_stop: _step_particles(delta, frame)

func _show_frame(frame: int) -> void:
    flat_material.albedo_texture = _texture(frame)
    lens_material.albedo_texture = _texture(frame)
    flat_mesh.mesh = _shade_shape(flat_shapes, frame)
    lens_mesh.mesh = _shade_shape(lens_shapes, frame)

func _local_to_uv(u: float, v: float, height: float = 0.0) -> Vector3:
    return Vector3((u - 0.5) * SIDE_LENGTH, height, (v - 0.5) * SIDE_LENGTH)

func _fade_box() -> Node3D:
    if not enable_target_fade or view_camera == null or target_node == null or effect_root == null:
        return null
    # Transform the camera ray into the actual target mesh's rotated/bobbing
    # local frame, so only pixels overlapping its 2x2x2 cube are attenuated.
    var marker: Node3D = target_node.get_node_or_null("FloatingBox") as Node3D
    return marker if marker != null else target_node

func _target_visibility(local: Vector3) -> float:
    var box := _fade_box()
    if box == null:
        return 1.0
    return _ray_visibility(box.to_local(view_camera.global_position),
        box.to_local(effect_root.to_global(local)))

func _ray_visibility(ray_start: Vector3, ray_end: Vector3) -> float:
    # The wide box holds the narrow one: most rays miss both in one test.
    if not _ray_box_intersects(ray_start, ray_end, 1.06):
        return 1.0
    if _ray_box_intersects(ray_start, ray_end, 0.94):
        return target_overlap_opacity
    return lerpf(target_overlap_opacity, 1.0, 0.65)

func _ray_box_intersects(start: Vector3, to_point: Vector3, half_size: float) -> bool:
    # Ray-box silhouette test; no comparison to the fragment's depth, because
    # slash remains in front of the target even when physically embedded.
    var d: Vector3 = to_point - start
    if d.length_squared() < 0.0000001: return false
    return AABB(Vector3.ONE * -half_size, Vector3.ONE * half_size * 2.0).intersects_ray(start, d) != null

func _flat_shape(frame: int) -> Array:
    var verts := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()
    # Each 8x8px tile exists only where the source PNG contains ink alpha.
    # Even total shader/material failure cannot produce a full-screen board.
    for cell in cutout_tiles[frame]:
        var u0: float = float(cell[0]) / 64.0
        var v0: float = float(cell[1]) / 64.0
        var u1: float = (float(cell[0]) + 1.0) / 64.0
        var v1: float = (float(cell[1]) + 1.0) / 64.0
        var base: int = verts.size()
        for uv in [Vector2(u0,v0),Vector2(u1,v0),Vector2(u1,v1),Vector2(u0,v1)]:
            verts.append(_local_to_uv(uv.x, uv.y))
            uvs.append(uv)
        indices.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
    return _with_distinct_points(verts, uvs, indices)

func _lens_shape(frame: int) -> Array:
    var verts := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()
    var geom: Dictionary = volume_frames[frame]
    var points: Array = geom.get("points", [])
    var triangles: Array = geom.get("triangles", [])
    if points.size() >= 3 and not triangles.is_empty():
        for side in [1.0, -1.0]:
            for p in points:
                var uv := Vector2(float(p[0]),float(p[1]))
                verts.append(_local_to_uv(uv.x, uv.y, float(p[2]) * side))
                uvs.append(uv)
        var n: int = points.size()
        for t in triangles:
            var a: int = int(t[0]); var b: int = int(t[1]); var c: int = int(t[2])
            if a >= n or b >= n or c >= n: continue
            indices.append_array(PackedInt32Array([a,c,b,a+n,b+n,c+n]))
    return _with_distinct_points(verts, uvs, indices)

func _with_distinct_points(verts: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> Array:
    var seen := {}
    var distinct := PackedVector3Array()
    var owner := PackedInt32Array()
    for v in verts:
        if not seen.has(v):
            seen[v] = distinct.size()
            distinct.append(v)
        owner.append(seen[v])
    return [verts, uvs, indices, distinct, owner]

## Only the fade over the target depends on this moment's camera.
func _shade_shape(shapes: Array[Array], frame: int) -> ArrayMesh:
    var mesh := ArrayMesh.new()
    if frame >= shapes.size() or (shapes[frame][2] as PackedInt32Array).is_empty(): return mesh
    var shape := shapes[frame]
    var colors := PackedColorArray()
    colors.resize((shape[0] as PackedVector3Array).size())
    colors.fill(Color.WHITE)
    var box := _fade_box()
    if box != null:
        var eye: Vector3 = box.to_local(view_camera.global_position)
        var ends: PackedVector3Array = (box.global_transform.affine_inverse() * effect_root.global_transform) * (shape[3] as PackedVector3Array)
        var shades := PackedColorArray()
        shades.resize(ends.size())
        for i in ends.size():
            shades[i] = Color(1, 1, 1, _ray_visibility(eye, ends[i]))
        var owner: PackedInt32Array = shape[4]
        for i in owner.size():
            colors[i] = shades[owner[i]]
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = shape[0]
    arrays[Mesh.ARRAY_TEX_UV] = shape[1]
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = shape[2]
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return mesh

func _step_particles(delta: float, frame: int) -> void:
    emitter_remainder += float(particle_rate) * delta
    var count: int = mini(int(emitter_remainder), 8)
    emitter_remainder -= float(count)
    for _i in range(count):
        if sparks.size() < MAX_PARTICLES: _spawn_particle(frame)
    var alive: Array[Dictionary] = []
    for spark in sparks:
        var s: Dictionary = spark
        s["age"] = float(s["age"]) + delta
        if float(s["age"]) < float(s["life"]):
            s["pos"] = (s["pos"] as Vector3) + (s["vel"] as Vector3) * delta
            alive.append(s)
    sparks = alive
    _draw_particles()

func _spawn_particle(frame: int) -> void:
    if frame >= frame_emitters.size(): return
    var pool: Array = frame_emitters[frame]
    if pool.is_empty(): return
    var uv: Array = pool[rng.randi_range(0,pool.size()-1)]
    var p := _local_to_uv(float(uv[0]),float(uv[1]),rng.randf_range(-0.018,0.018))
    var velocity := Vector3(rng.randf_range(-1,1),rng.randf_range(-0.5,0.5),rng.randf_range(-1,1)).normalized()
    sparks.append({"pos":p,"vel":velocity * rng.randf_range(0.16,0.60),
        "age":0.0,"life":rng.randf_range(0.17,0.40),
        "size":rng.randf_range(0.016,0.034) / (great_size * float(GREAT[great_stage]["size"]) if great_stage >= 0 else 1.0)})

func _draw_particles() -> void:
    if sparks.is_empty():
        particles_mesh.mesh = null
        return
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for spark in sparks:
        var p: Vector3 = spark["pos"]
        var v: Vector3 = spark["vel"]
        var size: float = float(spark["size"])
        var alpha: float = pow(1.0-float(spark["age"])/float(spark["life"]),1.3)
        var col := Color(1.0,0.25,0.25,alpha) if use_red_palette else Color(1,1,1,alpha)
        col.a *= _target_visibility(p)
        var half: float = size*0.5
        var p0 := p+Vector3(-half,0,-half)
        var p1 := p+Vector3(half,0,-half)
        var p2 := p+Vector3(half,0,half)
        var p3 := p+Vector3(-half,0,half)
        _tri(tool,p0,p1,p2,col)
        _tri(tool,p0,p2,p3,col)
        var tail: Vector3 = p-v.normalized()*size*2.0
        _tri(tool,p0,p3,tail,Color(col.r,col.g,col.b,col.a*0.25))
    particles_mesh.mesh = tool.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    st.set_color(color); st.add_vertex(a)
    st.set_color(color); st.add_vertex(b)
    st.set_color(color); st.add_vertex(c)
