extends Node3D
## 砲口の閃光、着弾の火花、車輪が滑った時の土ぼこり。当たる範囲の形は描かない。
const GUN := {"main": 0, "left": 1, "right": 2}
var emitters: Dictionary = {}
var particles: Array[Dictionary] = []
var hub_credit: Dictionary = {}
var events := {"main":0,"left":0,"right":0,"dust":0,"spark":0,"hit_main":0,"hit_gun":0,
    "ground_main":0,"ground_gun":0}
var charge_root: Node3D
var charge_center: MeshInstance3D
var hits: Array[Dictionary] = []
const ICE := Color(0.34,0.80,1.0)
const WHITE_HOT := Color(0.90,0.98,1.0)
const AMBER := Color(1.0,0.53,0.14)
const GOLD := Color(1.0,0.78,0.30)
const DUST := Color(0.67,0.61,0.54)
const SMOKE := Color(0.60,0.63,0.66)
var puff_mesh: SphereMesh
var grain_mesh: BoxMesh

func _ready() -> void:
    var pulse_mesh := SphereMesh.new()
    pulse_mesh.radial_segments = 6
    pulse_mesh.rings = 4
    puff_mesh = SphereMesh.new()
    puff_mesh.radial_segments = 6
    puff_mesh.rings = 4
    grain_mesh = BoxMesh.new()
    var spear := PrismMesh.new()
    spear.size = Vector3(1.0,1.0,1.0)
    for id in ["main","left","right"]:
        var main: bool = id == "main"
        emitters[id] = _register("QuadMuzzle_" + id, main, pulse_mesh, pulse_mesh if main else spear, 0.095 if main else 0.075, 2 if main else 3)
    charge_root = Node3D.new()
    charge_root.name = "QuadCannonCharge"
    charge_root.hide()
    add_child(charge_root)
    charge_center = _mesh(charge_root,pulse_mesh,WHITE_HOT,true)
    charge_center.scale = Vector3(0.42,0.42,0.19)
    for i in range(9):
        var heavy := i < 2
        hits.append(_register("QuadImpact_" + str(i), heavy, pulse_mesh, spear,
            0.24 if heavy else 0.17, 7 if heavy else 4))
    for i in range(32):
        var puff := i < 16
        var n := _mesh(self,puff_mesh if puff else grain_mesh,
            Color(0.48,0.42,0.33,0.28) if puff else Color(1.0,0.61,0.16,0.83),not puff)
        n.hide()
        particles.append({"mesh":n,"dust":puff,"t":0.0,"max_t":0.0,"size":1.0,"tone":DUST,"velocity":Vector3.ZERO})

func _register(id: String, heavy: bool, sphere: Mesh, spear: Mesh,
        duration: float, spark_count: int) -> Dictionary:
    var effect := Node3D.new()
    effect.name = id
    effect.hide()
    add_child(effect)
    var core := _mesh(effect,sphere,WHITE_HOT,true)
    var wash := _mesh(effect,sphere,ICE if heavy else AMBER,true)
    var streaks: Array[MeshInstance3D] = []
    for i in range(spark_count):
        streaks.append(_mesh(effect,spear,ICE if heavy else GOLD,true))
    return {"root":effect,"core":core,"wash":wash,"streaks":streaks,"remaining":0.0,
        "duration":duration,"heavy":heavy}

func _mesh(parent: Node, asset: Mesh, color: Color, additive: bool) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
    m.albedo_color = color
    n.mesh = asset
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(n)
    return n

func pulse(id: String) -> void:
    if not emitters.has(id): return
    emitters[id].remaining = emitters[id].duration
    events[id] += 1

## 主砲を撃った後、砲口の左右と前へ抜けて流れる煙。
func smoke(at: Vector3, way: Vector3) -> void:
    var side := way.cross(Vector3.UP).normalized()
    for i in range(6):
        var out := side * (1.0 if i % 2 == 0 else -1.0) if i < 4 else way
        var late := 0.5 * float(i / 2)
        _spawn(true, at + out * (0.35 + 0.4 * late), out * (2.6 - 1.2 * late) + way * 0.5 + Vector3.UP * (0.35 + 0.3 * late), 0.8 + 0.5 * late, 1.9 - 0.4 * late, SMOKE)

func cancel_muzzles() -> void:
    if is_instance_valid(charge_root): charge_root.hide()
    for e: Dictionary in emitters.values():
        e.remaining = 0.0
        (e.root as Node3D).hide()

func _axis(d: Vector3) -> Basis:
    return Basis.looking_at(d,Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP,true)

## 撃つ前に、砲身の奥が光り始める。
func charge_main(actor: Node3D, charge: float) -> void:
    if charge <= 0.0:
        charge_root.hide()
        return
    var at: Transform3D = actor.muzzle(0)
    charge_root.global_transform = Transform3D(_axis(at.basis.z),at.origin)
    charge_center.position.z = -0.10
    _tint(charge_center,WHITE_HOT,0.09 + 0.77*charge)
    charge_root.show()

func impact(at: Vector3, incoming_direction: Vector3, heavy: bool, grounded: bool = false) -> void:
    var chosen: Dictionary = {}
    for e: Dictionary in hits:
        if bool(e.heavy) != heavy: continue
        if chosen.is_empty() or float(e.remaining) < float(chosen.remaining): chosen = e
        if float(e.remaining) <= 0.0: break
    if chosen.is_empty(): return
    # Existing gameplay signal supplies the real contact. Facing the flash
    # back along the incoming art keeps it on the struck surface.
    var outward := -incoming_direction.normalized() if not incoming_direction.is_zero_approx() else Vector3.FORWARD
    var surface_root := at
    if grounded:
        outward = Vector3.UP
        surface_root.y += 0.022
    chosen.at = Transform3D(_axis(outward),surface_root)
    chosen.remaining = chosen.duration
    chosen.grounded = grounded
    var category := ("ground_main" if heavy else "ground_gun") if grounded else ("hit_main" if heavy else "hit_gun")
    events[category] += 1

func finish_impacts() -> void:
    # 決着で戦闘の進行は止まるが、画面は残る。火花と土ぼこりだけは、消えるまで自分で進める。
    set_process(true)

func _process(delta: float) -> void:
    var any_live := _drift(delta)
    for e in hits:
        _animate(e, delta, true)
        any_live = any_live or (e.root as Node3D).visible
    if not any_live: set_process(false)

func _tint(mesh: MeshInstance3D, rgb: Color, alpha: float) -> void:
    mesh.visible = alpha > 0.015
    (mesh.material_override as StandardMaterial3D).albedo_color = Color(rgb,alpha)

## 主砲の砲口炎。芯は前へ、脇の炎は砲口の左右へ抜ける。数コマで消え、後には煙だけが残る。
func _blast(e: Dictionary, delta: float) -> void:
    var t := clampf(1.0 - float(e.remaining) / float(e.duration), 0.0, 1.0)
    var open := 1.0 - pow(1.0 - t, 3.0)
    var fade := 1.0 - smoothstep(0.30, 1.0, t)
    var core := e.core as MeshInstance3D
    core.position.z = 0.55 + 0.70 * open
    core.scale = Vector3(0.66, 0.66, 2.2) * (1.10 - 0.75 * t)
    _tint(core, WHITE_HOT, fade)
    var wash := e.wash as MeshInstance3D
    wash.position.z = 0.05
    wash.scale = Vector3(1.15, 0.85, 0.7) * (0.8 + 0.3 * open)
    _tint(wash, ICE, 0.42 * fade * (1.0 - t))
    var tongues: Array[MeshInstance3D] = e.streaks
    for i in range(tongues.size()):
        var way := Vector3(1.0 if i % 2 == 0 else -1.0, 0.10, -0.35).normalized()
        var length := 1.35 * (0.55 + 0.6 * open)
        tongues[i].transform = Transform3D(_axis(way).scaled_local(Vector3(0.62, 0.46, length) * (1.0 - 0.45 * t)), way * (0.10 + 0.42 * length))
        _tint(tongues[i], WHITE_HOT.lerp(ICE, 0.6 * open), 0.55 * fade)
    e.remaining = maxf(0.0, float(e.remaining) - delta)

func _animate(e: Dictionary, delta: float, at_contact: bool) -> void:
    var parent := e.root as Node3D
    var alive := float(e.remaining)
    if alive <= 0.0:
        parent.hide()
        return
    # 位置は、必ず見せた後に渡す。隠したのと同じコマで動かすと、描画側へ伝わらず、前の着弾の場所で光ってしまう
    parent.show()
    if e.has("at"): parent.global_transform = e.at
    var heavy := bool(e.heavy)
    var t := clampf(1.0 - alive / float(e.duration),0.0,1.0)
    var fly := 1.0 - pow(1.0-t,2.1)
    var opacity := 1.0 - smoothstep(0.14,1.0,t)
    var spark_tint := ICE if heavy else GOLD
    var on_floor := bool(e.get("grounded",false))
    var scale_width := (0.78 if on_floor else (0.66 if at_contact else 1.04)) if heavy else (0.29 if at_contact else 0.18)
    var scale_depth := (0.39 if at_contact else 1.72) if heavy else (0.18 if at_contact else 0.52)
    var core := e.core as MeshInstance3D
    var wash := e.wash as MeshInstance3D
    core.position.z = scale_depth * (0.30 if at_contact else 0.45)
    core.scale = Vector3(scale_width,scale_width,scale_depth) * (1.0 - 0.45*fly)
    _tint(core,WHITE_HOT if heavy else GOLD,1.0 - smoothstep(0.04,0.50 if heavy else 0.64,t))
    wash.position.z = 0.08 if at_contact else 0.04
    wash.scale = Vector3(scale_width*1.84,scale_width*1.84,0.16 + 0.28*fly) * (0.78 + 0.49*fly)
    _tint(wash,spark_tint,0.49*(1.0 - smoothstep(0.05,0.62,t)))
    var streaks: Array[MeshInstance3D] = e.streaks
    for i in range(streaks.size()):
        var k := float(i)
        var phi := (k + (0.29 if at_contact else 0.17)) * TAU / float(streaks.size())
        var side := Vector3(cos(phi),sin(phi),0.0)
        var radial := (0.85 if on_floor else (0.80 if at_contact else (0.78 if heavy else 0.49)))
        var slant := (side*radial + Vector3.FORWARD*(-0.4 if at_contact else -0.8)).normalized()
        var base_reach := (0.19 + 0.54*fly) if at_contact else (0.06 + 0.39*fly)
        var reach := ((0.20 + (1.19 if at_contact else 1.64)*fly) if heavy else base_reach) * (0.76+0.15*float(i%3))
        var streak := streaks[i]
        var width := (0.052 if heavy else (0.039 if at_contact else 0.027)) * (1.0 - 0.56*t)
        var length := ((0.47 if at_contact else 0.72) if heavy else (0.31 if at_contact else 0.27)) * (0.77 + 0.33*fly) * (0.79+0.13*float(i%3))
        streak.transform = Transform3D(_axis(slant).scaled_local(Vector3(width,width,length)),
            slant*reach + side*scale_width*0.40)
        _tint(streak,spark_tint,(0.83 if i%2 == 0 else 0.63)*opacity)
    e.remaining = maxf(0.0, alive - delta)

func update_fx(delta: float, actor: Node3D) -> void:
    for id in emitters:
        var e: Dictionary = emitters[id]
        var root := e.root as Node3D
        if float(e.remaining) <= 0.0:
            root.hide()
            continue
        var at: Transform3D = actor.muzzle(GUN[id])
        root.show()
        root.global_transform = Transform3D(_axis(at.basis.z), at.origin)
        if bool(e.heavy): _blast(e, delta)
        else: _animate(e,delta,false)
    for e in hits: _animate(e,delta,true)
    _drift(delta)

## 土ぼこりと火の粉を流す。まだ残っていれば true。
func _drift(delta: float) -> bool:
    var left := false
    for p: Dictionary in particles:
        var mesh := p.mesh as MeshInstance3D
        if float(p.t) <= 0.0:
            mesh.hide()
            continue
        left = true
        p.t = maxf(0.0,float(p.t) - delta)
        var k := float(p.t) / float(p.max_t)
        mesh.global_position += (p.velocity as Vector3) * delta
        if bool(p.dust):
            mesh.scale = Vector3(0.30,0.15,0.30) * float(p.size) * (1.0 + 1.65 * (1.0 - k))
            (mesh.material_override as StandardMaterial3D).albedo_color = Color(p.tone, 0.43 * k)
        else:
            var fall: Vector3 = p.velocity
            fall.y -= 7.0 * delta
            p.velocity = fall
            mesh.global_position.y = maxf(0.028,mesh.global_position.y)
            mesh.transform.basis = _axis(fall.normalized()).scaled_local(Vector3(0.025,0.025,0.19 + 0.16 * k))
            (mesh.material_override as StandardMaterial3D).albedo_color = Color(1.0,0.58,0.14,0.85 * k)
    return left

func hub_step(key: String, point: Vector3, radius: float, travel: Vector3, enabled: bool) -> void:
    var length_m := travel.length()
    if not enabled or length_m < 0.005:
        hub_credit[key] = 0.0
        return
    var credit := float(hub_credit.get(key, 0.0)) + length_m
    if credit < 0.43:
        hub_credit[key] = credit
        return
    hub_credit[key] = fmod(credit, 0.43)
    var direction := travel / length_m
    var side := direction.cross(Vector3.UP)
    var y := maxf(0.042, point.y - radius + 0.052)
    var contact := Vector3(point.x,y,point.z) - direction * 0.12
    _spawn(true,contact,-direction * 1.36 + side * 0.24 + Vector3.UP * 0.29,0.43)
    _spawn(false,contact,-direction * 3.0 + side * 0.72 + Vector3.UP * 0.74,0.20)
    _spawn(false,contact,-direction * 2.16 - side * 1.22 + Vector3.UP * 0.55,0.16)

func _spawn(dust: bool, point: Vector3, speed: Vector3, period: float, size: float = 1.0, tone: Color = DUST) -> void:
    for p: Dictionary in particles:
        if bool(p.dust) != dust or float(p.t) > 0.0: continue
        p.t = period
        p.max_t = period
        p.size = size
        p.tone = tone
        p.velocity = speed
        var mesh := p.mesh as MeshInstance3D
        mesh.show()
        mesh.global_position = point
        var id := "dust" if dust else "spark"
        events[id] += 1
        return
