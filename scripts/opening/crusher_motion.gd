extends RefCounted
## SERA fiction: sample supplemental rigid art only. No tracking, gameplay,
## collisions or emitters. Does not advance a timer or alter old S04 joints.
## Calling sample twice with the same inputs is a true seek.
const SHOE_COUNT := 38
const BELT_COUNT := 17
const CRANE_NODES := ["CraneBoom", "CraneTip", "CranePulley", "CraneLine",
    "CraneBlock", "CraneGrab", "GrabJaw0", "GrabJaw1"]
const STRAIGHT := 4.29
const RADIUS := 0.619
const LENGTH := 2.0 * STRAIGHT + TAU * RADIUS
const CLOCK := &"crusher_clock_s"
const TRAVEL := &"crusher_travel_m"
var _actor: Node3D
var _nodes: Dictionary = {}
var _pads: Array[Node3D] = []
var _belt: Array[Node3D] = []
var _slats: Array[Vector3] = []
var _distance := INF
var _turn_travel:=0.0
var _ready := false
var _crane := false
# R02 pads share one unrotated mesh; R01 pads carried their rest angle in
# the vertices. The marker node tells the two exports apart.
var _plain_pads := false
const RollingBatches = preload("res://scripts/opening/rolling_batches.gd")
var _rolling: RefCounted


func bind(actor: Node3D) -> bool:
    _ready = false
    _crane = false
    _actor = actor
    _nodes.clear()
    _pads.clear()
    _belt.clear()
    _slats.clear()
    _distance = INF
    if not is_instance_valid(actor):
        return false
    for child in actor.find_children("*", "Node3D", true, false):
        _nodes[str(child.name)] = child
    for key in ["Roller0", "Roller1", "Rake",
            "ElbowL", "ElbowR", "WristL", "WristR", "Finger0", "Finger1", "Finger2",
            "Finger3", "DriveL0", "DriveL1", "DriveR0", "DriveR1"]:
        if not _nodes.has(key):
            return false
    for side in ["L", "R"]:
        for i in SHOE_COUNT:
            var pad := _nodes.get("Shoe%s_%02d" % [side, i]) as Node3D
            if pad == null:
                return false
            _pads.append(pad)
    _plain_pads = _nodes.has("ShoeFrames")
    _crane = _nodes.has("CraneBoom")
    if _crane:
        for key in CRANE_NODES:
            if not _nodes.has(key):
                return false
    else:
        for key in ["Conveyor", "BeltDrive0", "BeltDrive1"]:
            if not _nodes.has(key):
                return false
        for i in BELT_COUNT:
            var slat := _nodes.get("Belt_%02d" % i) as Node3D
            if slat == null:
                return false
            # Use authored rest, so rebinding cannot double-apply the scroll.
            _belt.append(slat)
            var q := 0.048 + i * 0.054
            var normal := Vector3(0., 3.410, -1.676).normalized()
            _slats.append(Vector3(0., 1.676, 3.410) * q + normal * 0.223)
    _rolling = actor.get_meta(RollingBatches.KEY, null) if actor.has_meta(RollingBatches.KEY) else null
    if not is_instance_valid(_rolling) and not bool(actor.get_meta(&"opening_full_draws", false)):
        var pack := RollingBatches.new()
        if pack.install(actor, _pads, _belt):
            _rolling = pack
    _ready = true
    return true


static func _on_loop(t: float) -> Vector3:
    # (depth, height relative to bogie, local angle) in artist space
    var q := fposmod(t, LENGTH)
    var r := RADIUS
    var a := STRAIGHT * 0.5
    if q <= STRAIGHT:
        return Vector3(-a + q, -r, 0.)
    if q <= STRAIGHT + PI * r:
        var theta := (q - STRAIGHT) / r
        return Vector3(a + r * sin(theta), -r * cos(theta), theta)
    if q <= 2.0 * STRAIGHT + PI * r:
        return Vector3(a - q + STRAIGHT + PI * r, r, PI)
    var theta := PI + (q - 2.0 * STRAIGHT - PI * r) / r
    return Vector3(-a + r * sin(theta), -r * cos(theta), theta)


func _set_travel(m: float, differential:float=0.) -> void:
    if _distance == m and _turn_travel==differential:return
    _distance=m
    _turn_travel=differential
    # The two tracks counter-rotate during a yard turn. All existing
    # gameplay callers retain identical travel with the zero default.
    for side in 2:
        var track:=m+differential*(-1.0 if side==0 else 1.0)
        for i in SHOE_COUNT:
            var d:=LENGTH*i/SHOE_COUNT
            var at:=_on_loop(d-track)
            _pads[side*SHOE_COUNT+i].transform=Transform3D(Basis(Vector3.RIGHT,at.z-(0. if _plain_pads else _on_loop(d).z)),Vector3(0.,at.y,-at.x))
        var angle:=fposmod(-track/RADIUS,TAU)
        var prefix:="DriveL" if side==0 else "DriveR"
        for n in 2:(_nodes[prefix+str(n)] as Node3D).rotation.x=angle


func sample(seconds: float, travel_m: float, closure: float, compression: float,
        recoil: float = 0., differential:float=0.) -> void:
    if not _ready or not is_instance_valid(_actor):
        return
    _actor.set_meta(CLOCK, seconds)
    _actor.set_meta(TRAVEL, travel_m)
    var moved := not _crane or _distance != travel_m or _turn_travel != differential
    _set_travel(travel_m,differential)
    var clamp_motion := clampf(closure, 0., 1.)
    var descent := clampf(compression, 0., 1.)
    var load := clampf(recoil, 0., 1.)
    var spin := fposmod(seconds * 1.84 + travel_m * 0.35 + descent * 0.73, TAU)
    (_nodes["Roller0"] as Node3D).rotation.x = spin
    (_nodes["Roller1"] as Node3D).rotation.x = -spin
    if _crane:
        _sample_crane(seconds, travel_m, clamp_motion, descent, load)
    else:
        _sample_belt(seconds, travel_m, descent, load)
    (_nodes["ElbowL"] as Node3D).rotation.x = -0.105 * clamp_motion + 0.06 * load
    (_nodes["ElbowL"] as Node3D).rotation.y = 0.57 * clamp_motion
    (_nodes["WristL"] as Node3D).rotation.y = -0.12 * clamp_motion
    (_nodes["ElbowR"] as Node3D).rotation.x = -0.128 * clamp_motion + 0.08 * load
    (_nodes["WristL"] as Node3D).rotation.x = 0.197 * clamp_motion - 0.06 * descent
    (_nodes["WristR"] as Node3D).rotation.x = 0.148 * clamp_motion - 0.08 * descent
    (_nodes["Rake"] as Node3D).rotation.z = -0.212 * clamp_motion
    for i in 4:
        var angle := i * PI * 0.5
        var axis := Vector3(-sin(angle), 0., -cos(angle))
        (_nodes["Finger" + str(i)] as Node3D).basis = Basis(axis, 0.234 * clamp_motion)
    if is_instance_valid(_rolling):
        _rolling.sync(moved)


func _sample_belt(seconds: float, travel_m: float, descent: float, load: float) -> void:
    (_nodes["Conveyor"] as Node3D).rotation.x = 0.052 * descent - 0.027 * load
    var scroll := seconds * 0.119 + travel_m * 0.039
    var travel_axis := Vector3(0., 1.676, 3.410)
    var cycle := BELT_COUNT * 0.054
    for i in BELT_COUNT:
        var step := i * 0.054
        _belt[i].position = _slats[i] + travel_axis * (fposmod(step + scroll, cycle) - step)
    for key in ["BeltDrive0", "BeltDrive1"]:
        (_nodes[key] as Node3D).rotation.x = fposmod(scroll * 17.1, TAU)


func _sample_crane(seconds: float, travel_m: float, grip: float, descent: float,
        load: float) -> void:
    # Secondary motion only: the crane is stowed while traversing. Lower
    # the grab a little with the collector's existing heavy press cue.
    # The full recovery travel lives in the asset inspection clip.
    var boom := _nodes["CraneBoom"] as Node3D
    boom.rotation.x = -0.061 * descent + 0.031 * load
    var line_length := lerpf(1.10, 1.32, smoothstep(0.0, 1.0, descent))
    var tip := _nodes["CraneTip"] as Node3D
    var line := _nodes["CraneLine"] as Node3D
    var block := _nodes["CraneBlock"] as Node3D
    var sway := sin(seconds * 2.0 - travel_m * 0.81) * (0.018 + load * 0.016)
    # Keep the line mostly vertical even when the vehicle or boom pitches.
    # Never accumulate transforms: a cinematic seek must reproduce the pose.
    boom.force_update_transform()
    var world_forward := _actor.global_basis.z.slide(Vector3.UP).normalized()
    if world_forward.length_squared() < 0.5:
        world_forward = Vector3.BACK
    var sideways := Vector3.UP.cross(world_forward).normalized()
    var upright := Basis(sideways, Vector3.UP, world_forward)
    tip.basis = boom.global_basis.orthonormalized().inverse() * upright * Basis(Vector3.BACK, sway)
    line.scale.y = line_length / 1.50
    block.position.y = -line_length
    (_nodes["CranePulley"] as Node3D).rotation.x = (line_length - 1.10) * 4.1
    (_nodes["CraneGrab"] as Node3D).rotation.y = 0.17 * grip + sway * 2.0
    var angle := lerpf(0.33, 0.43, smoothstep(0.0, 1.0, grip))
    for i in 2:
        var axis := Vector3.RIGHT if i == 0 else Vector3.LEFT
        (_nodes["GrabJaw%d" % i] as Node3D).basis = Basis(axis, angle)
