extends Node3D
## Gameplay pellets use SERA's existing collision/dodge/guard and swept-hit implementation.
## The clips, not this service, schedule attack times and muzzle transforms.
const Pellet = preload("res://scripts/enemy_projectile.gd")
## 弾の速さ(毎秒メートル)。見てから動ける速さにとどめる
const SHELL_SPEED := 38.0
const ROUND_SPEED := 26.0
## 共通の弾の威力に掛ける割合
const SHELL_POWER := 1.6
const ROUND_POWER := 0.26
signal projectile_hit(at: Vector3, direction: Vector3, bullet: bool, kind: int, light: bool, multiplier: float)
signal visual_impact(at: Vector3, direction: Vector3, heavy: bool, grounded: bool)
var visual_floor_y := NAN
var _ground_trace: Dictionary = {}
var can_fire := false
var head_destroyed := false
var pool: Array[Area3D] = []
var allocated: Dictionary = {}
var receiver: CharacterBody3D

var _main_shell: ArrayMesh
var _vulcan_pellet: ArrayMesh
var _vulcan_dark: StandardMaterial3D
var _main_wake: StandardMaterial3D
var _vulcan_wake: StandardMaterial3D
var _tracer_wake: StandardMaterial3D
var _wake_mesh: SphereMesh

signal virtual_shot(at: Vector3, direction: Vector3, channel: String)

## pace は弾の速さに掛ける割合。bright は、尾を長く明るく引く弾
func shoot(at: Vector3, direction: Vector3, heavy: bool, channel: String = "", pace: float = 1.0, bright: bool = false) -> bool:
    if not can_fire or receiver == null: return false
    var bullet: Area3D
    for b in pool:
        if bool(b.get("pool_available")):
            bullet = b
            break
    if bullet == null:
        if pool.size() >= 56: return false
        bullet = Pellet.new()
        bullet.set("pooled", true)
        bullet.connect("player_hit", _hit.bind(bullet))
        add_child(bullet)
        pool.append(bullet)
    allocated[bullet] = heavy
    bullet.call("activate_pooled", receiver, direction, (SHELL_SPEED if heavy else ROUND_SPEED) * pace, 0 if heavy else 1, at)
    _shape_trace(bullet, direction, heavy, bright)
    if is_finite(visual_floor_y):
        _ground_trace[bullet] = {"previous":at,"painted":false}
        set_physics_process(true)
    virtual_shot.emit(at, direction, channel)
    return true

func _ready() -> void:
    # Read after the stock per-projectile swept movement. No terrain
    # collision body, ray mask or player hit rule is changed.
    process_physics_priority = 10
    set_physics_process(false)
    # Reusable game art built once; the projectile Area3D and its shape remain
    # the stock SERA implementation. The leading face of this art is -Z.
    var main_surface := _finish_material(Color.WHITE, false)
    main_surface.vertex_color_use_as_albedo = true
    _main_shell = _faceted_profile(8,
        [[-0.68,0.011],[-0.43,0.126],[-0.26,0.177],[0.13,0.176],[0.28,0.129],[0.43,0.126],[0.54,0.016]],
        [Color(0.56,0.89,1.0),Color(0.08,0.25,0.36),Color(0.11,0.21,0.29),
         Color(0.65,0.92,1.0),Color(0.09,0.22,0.28),Color(0.35,0.77,0.93)])
    _main_shell.surface_set_material(0, main_surface)
    _vulcan_pellet = _faceted_profile(6,
        [[-0.198,0.018],[-0.105,0.066],[0.135,0.063],[0.194,0.023]],[])
    _vulcan_dark = _finish_material(Color(0.21,0.23,0.25),false)
    _vulcan_dark.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    _vulcan_dark.metallic = 0.22
    _vulcan_dark.roughness = 0.52
    _main_wake = _finish_material(Color(0.29,0.76,1.0,0.56),true)
    _vulcan_wake = _finish_material(Color(1.0,0.57,0.27,0.20),true)
    _tracer_wake = _finish_material(Color(1.0,0.66,0.30,0.62),true)
    _wake_mesh = SphereMesh.new()
    _wake_mesh.radial_segments = 6
    _wake_mesh.rings = 3

func _finish_material(tint: Color, glow: bool) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = tint
    if glow:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    return m

func _faceted_profile(sides: int, profile: Array, bands: Array) -> ArrayMesh:
    var shape := SurfaceTool.new()
    shape.begin(Mesh.PRIMITIVE_TRIANGLES)
    shape.set_smooth_group(-1)
    for level in range(profile.size() - 1):
        for side in range(sides):
            var color: Color = Color.WHITE
            if not bands.is_empty():
                color = (bands[level] as Color).darkened(0.20 if side % 2 == 1 else 0.0)
                if level == 2 and side % 2 == 0: color = Color(0.44,0.84,0.99)
            var a := _ring_vertex(profile[level], side, sides)
            var b := _ring_vertex(profile[level], side + 1, sides)
            var c := _ring_vertex(profile[level + 1], side, sides)
            var d := _ring_vertex(profile[level + 1], side + 1, sides)
            for p: Vector3 in [a,b,c,b,d,c]:
                shape.set_color(color)
                shape.add_vertex(p)
    for side in range(sides):
        var first: Array = profile.front()
        var last: Array = profile.back()
        for p: Vector3 in [Vector3(0,0,first[0]), _ring_vertex(first,side+1,sides), _ring_vertex(first,side,sides),
                Vector3(0,0,last[0]), _ring_vertex(last,side,sides), _ring_vertex(last,side+1,sides)]:
            shape.set_color(Color(0.52,0.78,0.86) if not bands.is_empty() else Color.WHITE)
            shape.add_vertex(p)
    shape.generate_normals()
    return shape.commit()

func _ring_vertex(cross_section: Array, side: int, sides: int) -> Vector3:
    var a := TAU * float(side) / float(sides)
    var r := float(cross_section[1])
    return Vector3(cos(a)*r, sin(a)*r, float(cross_section[0]))

func _shape_trace(bullet: Area3D, direction: Vector3, heavy: bool, bright: bool) -> void:
    var core := bullet.get_node_or_null("ProjectileCore") as MeshInstance3D
    var tail := bullet.get_node_or_null("ProjectileTail") as MeshInstance3D
    var hitbox := bullet.get_node_or_null("ProjectileCollision") as CollisionShape3D
    var up := Vector3.RIGHT if absf(direction.y) > 0.96 else Vector3.UP
    var axis_frame := Basis.looking_at(direction, up)
    if core != null:
        core.show()
        core.mesh = _main_shell if heavy else _vulcan_pellet
        core.material_override = null if heavy else _vulcan_dark
        core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        core.basis = axis_frame
    if tail != null:
        tail.show()
        tail.mesh = _wake_mesh
        tail.material_override = _main_wake if heavy else (_tracer_wake if bright else _vulcan_wake)
        tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        tail.position = -direction * (0.67 if heavy else (0.62 if bright else 0.27))
        tail.basis = axis_frame.scaled_local(Vector3(0.17,0.17,0.91) if heavy else (Vector3(0.055,0.055,1.15) if bright else Vector3(0.047,0.047,0.36)))
    if hitbox != null and hitbox.shape is SphereShape3D:
        (hitbox.shape as SphereShape3D).set_deferred("radius", 0.15 if heavy else 0.060)

func _physics_process(_delta: float) -> void:
    for b: Area3D in _ground_trace.keys():
        if not allocated.has(b) or bool(b.get("pool_available")):
            _ground_trace.erase(b)
            allocated.erase(b)
            continue
        var note: Dictionary = _ground_trace[b]
        if bool(note.painted): continue
        var point := b.global_position
        var previous: Vector3 = note.previous
        note.previous = point
        if previous.y < visual_floor_y or point.y > visual_floor_y or point.y >= previous.y: continue
        var contact := previous.lerp(point,clampf(inverse_lerp(previous.y,point.y,visual_floor_y),0.0,1.0))
        note.painted = true
        # Hide art only. Stock movement, receiver, pool and guards still work
        # unchanged; the fiction uses the drawn floor, not a new hit collider.
        for id in ["ProjectileCore","ProjectileTail"]:
            var art := b.get_node_or_null(id) as MeshInstance3D
            if art != null: art.hide()
        visual_impact.emit(contact,b.get("travel_direction"),bool(allocated[b]),true)
    if _ground_trace.is_empty(): set_physics_process(false)

func _hit(at: Vector3, direction: Vector3, b: Area3D) -> void:
    if not allocated.has(b): return
    var heavy := bool(allocated[b])
    var already_painted := bool((_ground_trace.get(b,{}) as Dictionary).get("painted",false))
    _ground_trace.erase(b)
    allocated.erase(b)
    if not already_painted: visual_impact.emit(at,direction,heavy,false)
    projectile_hit.emit(at, direction, true, 0 if heavy else 1, not heavy, SHELL_POWER if heavy else ROUND_POWER)

func clear_live_attacks() -> void:
    _ground_trace.clear()
    set_physics_process(false)
    allocated.clear()
    for b in pool:
        if not bool(b.get("pool_available")): b.call("retire")

# Camera/debug wiring is inherited from the shared HUD. It cannot start
# the training dummy's independent ranged cycle in this encounter.
func set_head_destroyed(broken: bool) -> void: head_destroyed = broken
func warning_in_progress() -> bool: return false
func set_attack_type(_selection: int) -> void: pass
func set_auto_fire(_enabled: bool) -> void: pass
func trigger_attack() -> void: pass
