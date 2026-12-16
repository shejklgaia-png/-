extends RefCounted
## Industrial cycle: line up → amber marking → collect → reset. The collector
## has no projectile source and no independent player controller or HP model.
## An attack is sampled once, at the end of its visible pressure stroke.
signal stroke(origin: Vector3, heading: Vector3, half_width: float, depth: float, cycle: int)
signal cue(name: String, at: Vector3)

enum Phase { ALIGN, MARK, CLOSE, RESET, STOP }
enum Cycle { GATHER, COMPACT, ADVANCE }
const CrusherMotion = preload("res://scripts/opening/crusher_motion.gd")
# Ground-plane sweep measured on the open R04 arms. Only the teeth and
# tracks reach below 1.43 m; the outer claw passes close to CRATE's brow.
const OUTER_CLEARANCE := 5.72
const PARTNER_CLEARANCE := 6.24

var phase := Phase.ALIGN
var mode := Cycle.GATHER
var warning := -1.0
var age := 0.0
var wait := 0.85
var heading := Vector3.BACK
var origin := Vector3.ZERO
var mark_time := 1.35
var press_time := 0.26
var half_width := 1.75
var depth := 4.15
var can_dodge := false
var _yaw := PI
var _count := 0
var _staggered := false
var _root: Node3D
var _actor: Node3D
var _shell: AnimatableBody3D
var _parts: Node3D
var _crate := Vector3.ZERO
var _initial := Transform3D.IDENTITY
var _arena := Vector3.ZERO
var _radius := 12.0
var _home_height := 1.53
var _poses: Dictionary = {}
var _bones: Dictionary = {}
var _mark: MeshInstance3D
var _paint: StandardMaterial3D
var _closure := 0.0
var _press := 0.0
var _stroke_base := Vector3.ZERO
var _drivetrain := CrusherMotion.new()
var _initial_clock := 0.0
var _initial_distance := 0.0
var _clock := 0.0
var _travel_m := 0.0
var _initial_lamp := true


func bind(anchor: Node3D, actor: Node3D, hull: AnimatableBody3D, parts_node: Node3D,
        boss_start: Transform3D, crate_pose: Transform3D, center: Vector3, radius: float) -> bool:
    _root = anchor
    _actor = actor
    _shell = hull
    _parts = parts_node
    _crate = crate_pose.origin
    _initial = boss_start
    _arena = center
    _radius = radius
    _home_height = anchor.position.y
    for key: String in ["House", "WingL", "WingR", "Platen", "Optic", "AmberLamp", "BogieL", "BogieR"]:
        var bone := actor.find_child(key, true, false) as Node3D
        if bone == null:
            return false
        _bones[key] = bone
        _poses[key] = bone.transform
    if not _drivetrain.bind(actor):
        return false
    _initial_clock = float(actor.get_meta(CrusherMotion.CLOCK, 0.0))
    _initial_distance = float(actor.get_meta(CrusherMotion.TRAVEL, 0.0))
    _initial_lamp = _bones["AmberLamp"].visible
    _paint = StandardMaterial3D.new()
    _paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _paint.cull_mode = BaseMaterial3D.CULL_DISABLED
    _paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    _mark = MeshInstance3D.new()
    _mark.name = "CollectionField"
    _mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _mark.visible = false
    _mark.material_override = _paint
    var plane := PlaneMesh.new()
    plane.size = Vector2.ONE
    _mark.mesh = plane
    _root.get_parent().add_child(_mark)
    return true


func reset(preserve_pose := false) -> void:
    phase = Phase.ALIGN
    _count = 0
    can_dodge = false
    _clock = _initial_clock
    _travel_m = _initial_distance
    age = 0
    wait = 0.85
    warning = -1.0
    _staggered = false
    _mark.hide()
    _yaw = atan2(_initial.basis.z.x, _initial.basis.z.z)
    _root.position = _initial.origin + Vector3.UP * _home_height
    _shell.rotation.y = _yaw
    _actor.global_transform = _initial
    _closure = clampf(absf(_bones["WingL"].rotation.y) / 0.73, 0, 1) if preserve_pose else 0.0
    _press = clampf((1.23 - _bones["Platen"].position.y) / 1.10, 0, 1) if preserve_pose else 0.0
    if not preserve_pose:
        restore()
        _pose(0.0, 0.0)
    _actor.reset_physics_interpolation()


func restore() -> void:
    if is_instance_valid(_mark):
        _mark.hide()
    for key: String in _bones:
        if is_instance_valid(_bones[key]):
            _bones[key].transform = _poses[key]
    if is_instance_valid(_actor):
        _bones["AmberLamp"].visible = _initial_lamp
        _drivetrain.sample(_initial_clock, _initial_distance,
            absf(_bones["WingL"].rotation.y) / 0.73, (1.23 - _bones["Platen"].position.y) / 1.10)


func halt() -> void:
    if phase == Phase.STOP:
        return
    age = 0.0
    warning = -1.0
    can_dodge = false
    phase = Phase.STOP
    _mark.hide()
    cue.emit("shutdown", _actor.global_position)


func _ground() -> Vector3:
    return _root.position - Vector3.UP * _home_height


func _travel(candidate: Vector3, player: Vector3) -> void:
    candidate.y = 0.0
    var offset := candidate - _arena
    offset.y = 0.0
    var limit := maxf(0.0, _radius - OUTER_CLEARANCE)
    candidate = _arena + offset.limit_length(limit)
    var from_crate := candidate - _crate
    from_crate.y = 0
    if from_crate.length() < PARTNER_CLEARANCE:
        if from_crate.is_zero_approx():
            return
        candidate = _crate + from_crate.normalized() * PARTNER_CLEARANCE
        candidate.y = 0.0
        if candidate.distance_squared_to(_arena) > limit * limit:
            return
    var before := player - _ground()
    var after := player - candidate
    before.y = 0
    after.y = 0
    if after.length() < 4.75 and after.length() < before.length():
        return
    _travel_m += (candidate - _ground()).dot(-Basis(Vector3.UP, _yaw).z)
    _root.position.x = candidate.x
    _root.position.z = candidate.z


func _sync() -> void:
    _shell.rotation.y = _yaw
    _actor.global_transform = Transform3D(Basis(Vector3.UP, _yaw), _ground())


func _pose(clamp_weight: float, compression: float, recoil: float = 0.0) -> void:
    _closure = clamp_weight
    _press = compression
    var left: Node3D = _bones["WingL"]
    var right: Node3D = _bones["WingR"]
    var pressure: Node3D = _bones["Platen"]
    var house: Node3D = _bones["House"]
    left.rotation.y = -0.73 * clamp_weight if _parts.call("is_intact", "wing_l") else 0.14
    right.rotation.y = 0.73 * clamp_weight if _parts.call("is_intact", "wing_r") else -0.14
    pressure.position.y = 1.23 - 1.1 * compression
    house.position.y = 1.45 - recoil * 0.11
    house.rotation.x = recoil * -0.048
    var optic: Node3D = _bones["Optic"]
    optic.rotation.x = -0.19 - 0.06 * compression
    optic.rotation.y = 0.1 * sin(age * 2.8) if phase == Phase.ALIGN else 0.0
    _drivetrain.sample(_clock, _travel_m, _closure, _press, recoil)


func allow_recovery() -> void:
    # Pause an uncommitted scan once, never cancel a visible warning or hit.
    if phase == Phase.ALIGN:
        age = 0.0
        wait = 1.05


func _begin_cycle(lesson: String, ratio: float) -> void:
    phase = Phase.MARK
    age = 0.0
    can_dodge = true
    _count += 1
    mode = Cycle.GATHER
    if lesson == "guard":
        mode = Cycle.COMPACT
    elif lesson in ["protect", "lock"]:
        mode = [Cycle.ADVANCE, Cycle.GATHER, Cycle.COMPACT][_count % 3]
    if mode == Cycle.COMPACT and not _parts.call("is_intact", "intake"):
        mode = Cycle.ADVANCE
    if mode == Cycle.GATHER and not _parts.call("is_intact", "wing_l") and not _parts.call("is_intact", "wing_r"):
        mode = Cycle.ADVANCE
    mark_time = 1.60 if lesson not in ["protect", "lock"] else lerpf(0.94, 1.36, ratio)
    press_time = 0.32 if mode == Cycle.ADVANCE else 0.22
    half_width = [2.25, 2.15, 1.86][mode]
    depth = [3.92, 3.65, 4.25][mode]
    _stroke_base = _ground()
    heading = -Basis(Vector3.UP, _yaw).z
    origin = _stroke_base + heading * 3.35
    _mark.scale = Vector3(half_width * 2.0, 1, depth)
    _mark.rotation.y = _yaw
    _mark.position = origin + heading * (depth * 0.5)
    _mark.position.y = 0.012
    _mark.show()
    warning = 0.0
    cue.emit("mark", origin)


func advance(delta: float, player: Vector3, lesson: String, hp_ratio: float,
        broken: bool, staggered: bool = false) -> void:
    if delta <= 0:
        return
    if phase == Phase.STOP:
        age += delta
        var collapse := smoothstep(0.0, 0.72, age)
        _clock += delta * (1.0 - collapse)
        _pose(lerpf(_closure, 0.12, collapse), lerpf(_press, 0.9, collapse), collapse)
        _bones["House"].rotation.x = -0.115 * collapse
        _bones["Optic"].rotation.x = -0.25 * collapse
        _bones["AmberLamp"].visible = false
        return
    if broken:
        if not _staggered:
            cue.emit("jam", _ground())
        _staggered = true
        _mark.hide()
        warning = -1.0
        can_dodge = false
        phase = Phase.RESET
        age = 0
        _pose(_closure, _press, 0.65)
        return
    _staggered = false
    if staggered:
        # Weak stagger stalls the drive without erasing the telegraph.
        # Only a real part break cancels the order. Otherwise taps alone
        # could permanently keep resetting the collector to ALIGN.
        _pose(_closure, _press, 0.37)
        return
    _clock += delta
    age += delta
    var to_player := player - _ground()
    to_player.y = 0
    var dist := to_player.length()
    match phase:
        Phase.ALIGN:
            var goal := atan2(-to_player.x, -to_player.z)
            _yaw = rotate_toward(_yaw, goal, delta * 1.32)
            _pose(move_toward(_closure, 0.0, 1.8 * delta), move_toward(_press, 0.0, 2.5 * delta))
            if lesson in ["approach", "pursuit", "strike", "combo"] and hp_ratio > 0.89:
                # The scan tracks Sera without striking before movement and
                # a combo have been taught. No automatic lesson advancement.
                if lesson == "pursuit" and dist < 7.30:
                    _travel(_ground() - to_player.normalized() * delta, player)
                elif lesson != "approach" and dist > 8.1:
                    _travel(_ground() + to_player.normalized() * delta * 1.25, player)
            elif dist > 6.26:
                _travel(_ground() + to_player.normalized() * delta * 2.3, player)
            elif age >= wait and absf(angle_difference(_yaw, goal)) < 0.19:
                _begin_cycle(lesson, hp_ratio)
        Phase.MARK:
            warning = minf(1.0, age / mark_time)
            var tense := smoothstep(0.1, 0.97, warning)
            _paint.albedo_color = Color(1.0, 0.58 - 0.35 * tense, 0.09,
                0.11 + 0.14 * tense + 0.04 * sin(age * 13.0))
            _pose(0.18 * tense, 0.18 * tense if mode == Cycle.COMPACT else 0.0, -0.6 * tense)
            if warning >= 1.0:
                phase = Phase.CLOSE
                age = 0.0
                cue.emit("close", origin)
        Phase.CLOSE:
            var t := minf(1.0, age / press_time)
            var stroke_weight := t * t
            if mode == Cycle.ADVANCE:
                _travel(_stroke_base + heading * 1.32 * stroke_weight, player)
            _pose(lerpf(0.18, 1.0 if mode == Cycle.GATHER else 0.58, stroke_weight),
                lerpf(0.18 if mode == Cycle.COMPACT else 0.0, 1.0, stroke_weight), stroke_weight)
            if t >= 1.0:
                can_dodge = false
                phase = Phase.RESET
                age = 0.0
                warning = -1.0
                _mark.hide()
                cue.emit("impact", origin + heading * 1.7)
                stroke.emit(origin, heading, half_width, depth, int(mode))
        Phase.RESET:
            var settle := smoothstep(0.0, 0.33, age)
            _pose(move_toward(_closure, 0, delta * 1.4 * settle),
                move_toward(_press, 0, delta * 1.35 * settle), 1.0 - settle)
            if age >= 1.2:
                phase = Phase.ALIGN
                age = 0.0
                wait = 0.95 if lesson == "protect" else 1.4
    _sync()
