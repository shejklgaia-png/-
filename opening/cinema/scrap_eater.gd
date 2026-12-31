extends RefCounted
## High-model film only: the scrap eater worn over the reclaimer. The old
## machine keeps every joint, anchor and clock and is simply not drawn; the new
## shape is a child of it and is posed from those joints after each sample.
## Seeking twice to one time gives one picture: nothing here keeps a timer.
const Catalog = preload("res://scripts/sera_prototype_catalog.gd")
const Surface = preload("res://scripts/opening/reclaimer_surface.gd")
const GLASS = preload("res://shaders/scrap_eater_glass.gdshader")
## The scrap eater in the film's red, every part with its own distance meshes.
const FILE := "res://opening/cinema/clips/ScrapEater.scn"
const BODY := &"ScrapEater"

const K := 0.86 # size against the battle model
const PITCH := 0.507 * K
const SLAT := 0.273 * K
const FRONT := 0.793319 * K
const REAR := 0.656789 * K
const GAUGE := 2.873 * K # half the distance between the tracks
const TOP := Vector3(0.0, 0.053819, 0.998551)
const JIB := 4.42 # modelled length of one jib stage
const RIDE := 0.36 # the jib runs this far above the rope's own point
const THIGH := 3.85 * 0.65 * K # upper arm, for the hose
const HOSE := 0.41 * 0.65 * K

var _cast
var _root: Node3D
var _n: Dictionary = {}
var _rest: Dictionary = {}
var _weld := preload("res://opening/cinema/eater_weld.gd").new()
var _old: Array[GeometryInstance3D] = []


static func wanted() -> bool:
    return Catalog.high_models_only and ResourceLoader.exists(FILE)


static func _load() -> Node3D:
    var made := (load(FILE) as PackedScene).instantiate() as Node3D
    if made == null: return null
    Surface.style(made)
    for mesh: MeshInstance3D in made.find_children("*Glass*", "MeshInstance3D", true, false):
        var box := mesh.mesh.get_aabb()
        var eye := str(mesh.name).contains("Eye")
        var pane := ShaderMaterial.new()
        pane.shader = GLASS
        pane.set_shader_parameter("middle", box.get_center())
        pane.set_shader_parameter("reach", Vector2(box.size.x * 0.5, Vector2(box.size.y, box.size.z if eye else 0.0).length() * 0.5))
        pane.set_shader_parameter("kind", 0 if eye else 1)
        pane.set_shader_parameter("depth", (0.045 if eye else 0.075) * K)
        mesh.material_override = pane
    # Lamps and glass sit inside the body's own shadow.
    for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return made


## Call once the reclaimer's joints are bound and before its outline is made.
func install(cast) -> bool:
    if not wanted(): return false
    _cast = cast
    var salvage: Node3D = cast.salvage
    for piece: GeometryInstance3D in salvage.find_children("*", "GeometryInstance3D", true, false):
        if (piece is MeshInstance3D or piece is MultiMeshInstance3D) and piece.visible: _old.append(piece)
    _root = _load()
    if _root == null:
        _old.clear()
        return false
    _root.name = BODY
    salvage.add_child(_root)
    for joint: Node3D in _root.find_children("SE_*", "Node3D", true, false):
        var key := str(joint.name).trim_prefix("SE_")
        _n[key] = joint
        _rest[key] = joint.transform
    _weld.setup(_root)
    var panels := {}
    for row: Array in [["intake", "Scoop"], ["wing_l", "Yaw_L"], ["wing_r", "Yaw_R"]]:
        panels[row[0]] = (_n[row[1]] as Node3D).find_children("*", "MeshInstance3D", true, false)
    salvage.set_meta(&"opening_worn_panels", panels)
    _wear(true)
    return true


func _wear(on: bool) -> void:
    if is_instance_valid(_root): _root.visible = on
    for piece in _old:
        if is_instance_valid(piece): piece.visible = not on


## The lesson fights the reclaimer itself; hand its own shape back.
func release() -> void:
    if _root != null: _wear(false)


## And wear the new one again for the departure after it.
func resume() -> void:
    if _root != null: _wear(true)


func _local(node: Node3D) -> Transform3D:
    return _cast.salvage.global_transform.affine_inverse() * node.global_transform


func _pose(key: String, basis: Basis, offset := Vector3.ZERO) -> void:
    (_n[key] as Node3D).transform = Transform3D(basis, (_rest[key] as Transform3D).origin + offset)


static func _turn(degrees: float) -> Basis:
    return Basis(Vector3.RIGHT, deg_to_rad(degrees))


static func _along(way: Vector3) -> Basis:
    # +Z along `way`, +X kept across the machine
    var z := way.normalized()
    var y := z.cross(Vector3.RIGHT).normalized()
    return Basis(y.cross(z), y, z)


func follow() -> void:
    if _root == null or not _root.visible or not _cast.salvage.visible: return
    var salvage: Node3D = _cast.salvage
    var joints: Dictionary = _cast.joints
    var base: Dictionary = _cast.reclaimer_base
    var clock := float(salvage.get_meta(&"crusher_clock_s", 0.0))
    var travel := float(salvage.get_meta(&"crusher_travel_m", 0.0))
    var turned: float = _cast.collector._turn_travel * -GAUGE / 1.52 # fed as 1.52 m a radian, the other way round
    # hull: the house's own shake and settling
    var sink: float = clampf(joints.House.position.y - base.House.origin.y, -0.115, 0.05)
    var nod: float = joints.House.rotation.x - (base.House as Transform3D).basis.get_euler().x
    _pose("Root", (_rest.Root as Transform3D).basis, Vector3.UP * 0.015) # soles on the road
    _pose("Body", Basis(Vector3.RIGHT, -nod * 0.6), Vector3.UP * sink)
    # the press becomes the scoop's bite; the scoop itself never sinks into the road
    var bite: float = clampf((base.Platen.origin.y - joints.Platen.position.y) / 0.96, -0.1, 1.1)
    (_n.Scoop as Node3D).transform = (_n.Body as Node3D).transform.affine_inverse() * (_rest.Body as Transform3D) * (_rest.Scoop as Transform3D) * Transform3D(_turn(-4.0 * bite), Vector3.DOWN * 0.065)
    _pose("RollU", Basis(Vector3.RIGHT, -_roller(1)))
    _pose("RollD", Basis(Vector3.RIGHT, -_roller(0)))
    var glance: Vector3 = ((base.Optic as Transform3D).basis.inverse() * joints.Optic.transform.basis).orthonormalized().get_euler()
    _pose("Head", Basis(Vector3.UP, 0.175 * tanh(glance.y / 0.175)) * Basis(Vector3.RIGHT, clampf(-glance.x * 0.5, -0.10, 0.05)))
    _pose("Lamp", Basis(Vector3.UP, joints.AmberLamp.rotation.y))
    (_n.BeaconLit as Node3D).visible = joints.AmberLamp.visible
    _tracks(travel - turned, travel + turned, clock * 0.119 + travel * 0.039)
    var shut := clampf(absf(joints.WingL.rotation.y - (base.WingL as Transform3D).basis.get_euler().y) / 0.73, 0.0, 1.5)
    _arm("L", shut, clock)
    _arm("R", shut, clock + 1.7)
    _crane()
    _weld.pose()


func _roller(i: int) -> float:
    var roller := _cast.salvage.find_child("Roller%d" % i, true, false) as Node3D
    return roller.rotation.x if roller != null else 0.0


func _tracks(left: float, right: float, belt: float) -> void:
    for s: String in ["L", "R"]:
        var w := left if s == "L" else right
        var f := fposmod(w, PITCH)
        _pose("ShB_" + s, Basis.IDENTITY, Vector3(0.0, 0.0, -f))
        _pose("ShT_" + s, Basis.IDENTITY, TOP * f)
        _pose("ShF_" + s, Basis(Vector3.RIGHT, f / FRONT))
        _pose("ShR_" + s, Basis(Vector3.RIGHT, f / REAR))
        _pose("WhF_" + s, Basis(Vector3.RIGHT, fposmod(w / FRONT, TAU)))
        _pose("WhB_" + s, Basis(Vector3.RIGHT, fposmod(w / REAR, TAU)))
    _pose("Belt", Basis.IDENTITY, Vector3(0.0, 0.0, fposmod(belt, SLAT)))


## Reach forward as the old arms close. The numbers stay inside the machine's own limits.
func _arm(s: String, shut: float, clock: float) -> void:
    var side := 1.0 if s == "L" else -1.0
    var close := minf(shut, 1.2)
    var yaw := (50.0 if s == "L" else 56.0) - 15.0 * close + 1.1 * sin(clock * 0.83)
    var lift := (38.0 if s == "L" else 44.0) + 4.0 * close + 0.9 * sin(clock * 1.27)
    var bend := (92.0 if s == "L" else 98.0) - 16.0 * close + 1.4 * sin(clock * 0.97 + 0.6)
    var reach := 0.18 * close
    _pose("Yaw_" + s, Basis(Vector3.UP, deg_to_rad(side * yaw)))
    _pose("Upper_" + s, _turn(-lift))
    _pose("Fore_" + s, _turn(bend))
    _pose("Ext_" + s, Basis.IDENTITY, Vector3(0.0, 0.0, reach))
    _pose("Wrist_" + s, _turn(90.0 - (bend - lift) + (12.0 if s == "L" else 0.0) - 14.0 * close))
    _pose("Spin_" + s, Basis(Vector3.BACK, deg_to_rad(side * (105.0 if s == "L" else 48.0))))
    if s == "R":
        for i in 5: _pose("Claw%d" % (i + 1), Basis(Vector3.BACK, -TAU * i / 5.0) * _turn(-(24.0 - 24.0 * close)))
    else: _pose("Bucket", _turn(-18.0 * close))
    _hose(s, deg_to_rad(bend), reach)


# A hose of rigid links from the upper arm, round the elbow, to the wrist. Its length never changes.
func _hose(s: String, bend: float, reach: float) -> void:
    var u := 0.65 * K
    var c := cos(bend)
    var q := sin(bend)
    var p0 := (Vector2(0.64, 2.20) if s == "R" else Vector2(0.65, 2.12)) * u
    var d0 := Vector2(0.55, 0.84)
    var y := 0.60 * u
    var z := (1.52 + 0.74) * u + reach
    var p1 := Vector2(y * c - z * q, THIGH + y * q + z * c)
    var d1 := Vector2(-0.80 * c - 0.6 * q, -0.80 * q + 0.6 * c)
    var lo := 0.02
    var hi := 3.4
    var line := PackedVector2Array()
    var total := 0.0
    for pass_index in 12:
        var h := (lo + hi) * 0.5
        line = PackedVector2Array([p0])
        total = 0.0
        for i in range(1, 29):
            line.append(p0.bezier_interpolate(p0 + d0 * h, p1 - d1 * h, p1, i / 28.0))
            total += line[i].distance_to(line[i - 1])
        if total < HOSE * 12.0: lo = h
        else: hi = h
    var knots: Array[Vector2] = [p0]
    var gone := 0.0
    var at := 1
    for k in range(1, 13):
        var goal := total * k / 12.0
        while at < 28 and gone + line[at].distance_to(line[at - 1]) < goal:
            gone += line[at].distance_to(line[at - 1])
            at += 1
        knots.append(line[at - 1].lerp(line[at], clampf((goal - gone) / maxf(line[at].distance_to(line[at - 1]), 1e-6), 0.0, 1.0)))
    for k in 12:
        var way := knots[k + 1] - knots[k]
        (_n["Hose%d_%s" % [k + 1, s]] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, atan2(-way.x, way.y)), Vector3(0.0, knots[k].x, knots[k].y))


func _place(key: String, basis: Basis, at: Vector3) -> void:
    (_n[key] as Node3D).transform = Transform3D(basis, at)


## The belt carrier is the boom. It aims at the old boom's end wherever that is lifted to,
## and the head slides in it for the few centimetres their hinges differ by.
func _crane() -> void:
    var rescue = _cast.rescue
    var crane: Dictionary = rescue.crane
    if crane.is_empty(): return
    for key: String in ["CraneTip", "CranePulley", "CraneLine", "CraneBlock", "CraneGrab", "GrabJaw0", "GrabJaw1"]:
        (_n[key] as Node3D).transform = _local(crane[key])
    (_n.CraneLine as Node3D).visible = (crane.CraneLine as Node3D).visible
    var a: Vector3 = _local(crane.CraneBoom) * (rescue._rest.CraneTip as Transform3D).origin
    var b: Vector3 = (_n.CraneTip as Node3D).position
    var body: Transform3D = _local(_n.Body)
    var foot: Vector3 = body * (_rest.Conv as Transform3D).origin
    var boom := Transform3D(_along(a - foot), foot)
    (_n.Conv as Node3D).transform = body.affine_inverse() * boom
    _place("BoomHead", boom.basis, a)
    # rams that raise it: cylinder on the deck, rod on the boom, one sleeve between
    var low: Vector3 = body * (_rest.PropA as Transform3D).origin
    var high: Vector3 = boom * (_rest.PropB as Transform3D).origin
    var span := low.distance_to(high)
    var push := _along(high - low)
    (_n.PropA as Node3D).transform = body.affine_inverse() * Transform3D(push, low)
    (_n.PropB as Node3D).transform = boom.affine_inverse() * Transform3D(_along(low - high), high)
    _place("PropMid", push, low + push.z * clampf((span - 0.19) * 0.5 - 0.43, 0.0, maxf(span - 0.90, 0.0)))
    # the jib: three stages at even spacing, as the film has always run them out
    var out := a.distance_to(b)
    var shown := out > 0.054
    for key: String in ["Jib0", "Jib1", "Jib2", "JibNose"]: (_n[key] as Node3D).visible = shown
    if shown:
        var way := (b - a) / out
        var aim := Basis.looking_at(way, Vector3.UP)
        var top := a + Vector3.UP * RIDE
        for i in 3:
            var tail := 0.42 if i == 0 else 0.0
            _place("Jib%d" % i, aim.scaled_local(Vector3(1.0, 1.0, (out / 3.0 + tail) / JIB)), top + way * (out * i / 3.0 - tail))
        _place("JibNose", aim, top + way * out)
    for rail: Node3D in rescue._rails: rail.visible = false
