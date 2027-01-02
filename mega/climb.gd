extends Node3D
## 超巨大重機「登り」の試作。操作は台本で再生するが、速さ・動き・カメラの式は本編の値を使う。
## セラの足の処理は床の高さ0が前提なので、セラは常に高さ0に置き、機体と背景の方を下げる。
signal ticked
const SERA = preload("res://scripts/sera_rig.gd")
const DIRS = preload("res://scripts/sera_motion_direction.gd")
const Areas = preload("res://scripts/sera_battle_areas.gd")
const Boss = preload("res://mega/boss_show.gd")
const Fx = preload("res://mega/fx.gd")
const RUN := 4.875
const STEP := 1.0 / 60.0
var DT := STEP; var pace := 1.0:      # pace: 時間の流れる速さ。1コマで進む時間そのものを縮めるので、動き・破片・煙・カメラが同じ割合でゆっくりになる
    set(v): pace = v; DT = STEP * v
var opt := {"out": "", "from": "0", "to": "999", "step": "2", "start": "S0", "until": ""}
var world := Node3D.new(); var lean := Node3D.new(); var player: CharacterBody3D; var rig: Node3D
const Kit_ := preload("res://mega/mega_kit.gd")
var thru: RefCounted = preload("res://mega/thru.gd").new(); var sun_map: Node; var key := Vector3(-0.45, 0.65, 0.70); var boss: Node3D; var fx: Node3D; var cam: Camera3D; var stage: Node3D; var shade: MeshInstance3D; var mark: MeshInstance3D
var trail: Node3D; var burst: Node3D
var T := 0.0; var tick_n := 0
# セラ
var P := Vector3.ZERO           # 機体の座標(on=true)か場面の座標
var on := false; var carrier := ""   # 乗っている部品
var way := Vector3.ZERO; var act := ""; var slope := Vector2.ZERO; var vel := Vector3.ZERO; var bodyyaw := 0.0
var trail_live := false; var ghost := 0.0; var face := Vector3.ZERO
# 目標とカメラ
var cam_at := Callable(); var lock: Callable; var lock_on := false; var lock_name := ""; var lock_hp := -1.0
var cs := {"r": 7.6, "h": 3.4, "x": 0.0, "yaw": 0.0, "w": 0.30, "fov": 61.0, "k": 4.0, "ahead": 5.0, "up": 1.5}
var ctw: Array = []; var shot := {}; var shot_w := 0.0; var shot_goal := 0.0; var shot_rate := 1.6
var cyaw := 0.0; var cpos := Vector3.ZERO; var caim := Vector3.ZERO; var cut := true
# 画面
var hud: Control; var title := ""; var title_no := ""; var title_t := 0.0; var hint := ""; var show_ui := false; var clean := false; var height := 0.0
var finger := ""; var finger_dir := Vector2.ZERO; var finger_t := 0.0; var finger_hold := 0.0
var draws := 0; var prims := 0; var fade := 0.0; var big := ""; var big2 := ""
var tags: Array = []
var log_snd: Array = []; var stats: Array = []; var marks: Array = []; var path_log: Array = []
var ended := false; var frame_no := 0

func comma(n: int) -> String:
    var t := str(n); var o := ""
    while t.length() > 3: o = "," + t.right(3) + o; t = t.left(-3)
    return t + o
var warden: Node3D = null; var room := AABB()      # 最後の番人 / カメラが出ない部屋の範囲
var mobs: Node3D = null; var lines: Node = null
## 小型の敵の弾が体に触れた。台本では、防いでいれば弾き、そうでなければ弾を消すだけ
func graze(p: Vector3) -> bool:
    if act == "jump": return false
    if act == "guard": rig.call("trigger_guard_reaction"); burst.call("start_burst", p, Vector3.UP); snd("guard", 0.8)
    return true
func snd(n: String, v := 1.0, delay := 0.0) -> void: log_snd.append([snappedf(T + delay, 0.001), n, v])

var air: Environment
func _ready() -> void:
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    process_priority = -100; process_physics_priority = -100
    if opt.out != "": RenderingServer.render_loop_enabled = false
    set_meta("sera_quad_lazy_loadout", true)
    var we := WorldEnvironment.new(); var env := Environment.new(); air = env; env.background_mode = Environment.BG_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 0.60; we.environment = env; add_child(we)
    var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -24, 0); sun.light_energy = 1.7; add_child(sun)
    add_child(world); add_child(lean)
    stage = load("res://scripts/sera_battle_stage.gd").new(); stage.build(load("res://mega/mega_kit.gd").area(), 3); stage.tint(env, sun); world.add_child(stage)
    shade = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(76, 116); shade.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://mega/ground_shade.gdshader"); shade.material_override = sm; shade.set_meta("sera_no_view_edges", true); world.add_child(shade)
    fx = Fx.new(); boss = Boss.new(); boss.fx = fx; world.add_child(boss); world.add_child(fx); boss.setup()
    if opt.get("seen", "0") == "1": boss.arms.solids(); Kit_.only_seen(boss.parts, "res://mega/mega_seen.glb")
    sun_map = load("res://mega/sun.gd").new(int(opt.get("sunres", "1024"))); sun_map.on = opt.get("sun", "1") == "1"; add_child(sun_map); boss.sun = sun_map; sun_map.cast(boss)
    fx.ground = func(p: Vector3) -> float: var iv: Transform3D = boss.transform.affine_inverse(); var a: Vector3 = iv * p; var h: Dictionary = boss.arms.ray(a, a + Vector3.DOWN * 34.0, ["head", "jaw", "horn", "eye", "arm", "boom"]); return boss.W(h.p).y if not h.is_empty() else (boss.W(Vector3(a.x, 5.0, a.z)).y if warden != null else maxf(p.y - 34.0, 0.0))
    player = CharacterBody3D.new(); player.name = "Player"; player.set_meta("sera_player_outline", true); lean.add_child(player)
    rig = SERA.new(); rig.set_meta("wr05_fps", 60.0); rig.name = "SeraRig"; rig.set_meta("sera_combat_neck_fit", true); rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    rig.position.y = 0.195; player.add_child(rig); rig.call("enable_v107_locomotion"); rig.add_child(load("res://scripts/sera_far_side.gd").new())
    var gear: RefCounted = rig.equipment_handler
    for q in ["head", "torso", "arms", "legs"]: gear.call("select_part", q, "WHT", false)
    gear.call("select_part", "weapon_r", "AMB", false); gear.call("select_part", "weapon_l", "AMB", false)
    # 足元の丸い影
    mark = MeshInstance3D.new(); var mp := PlaneMesh.new(); mp.size = Vector2(2.4, 2.4); mark.mesh = mp; var mm := ShaderMaterial.new(); mm.shader = load("res://mega/ground_shade.gdshader")
    mm.set_shader_parameter("half_size", Vector2(6.2, 6.2)); mm.set_shader_parameter("pad", Vector2(0.4, 0.4)); mm.set_shader_parameter("strength", 0.5); mark.material_override = mm; mark.set_meta("sera_no_view_edges", true); lean.add_child(mark)
    # 単独再生だけ新規作成。戦闘シーンの setup では本編カメラを借りる。
    cam = Camera3D.new()
    cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.far = 420.0; cam.near = 0.1; add_child(cam); cam.make_current()
    burst = load("res://scripts/hit_burst.gd").new(); world.add_child(burst); burst.set("view_camera", cam); burst.set("target_node", boss)
    trail = load("res://scripts/sword_trail.gd").new(); add_child(trail)
    for q in [["view_camera", cam], ["target_node", boss], ["player_node", player], ["rig_node", rig]]: trail.set(q[0], q[1])
    trail.call("attach_to_rig", rig)
    var edges: Node = load("res://scripts/sera_view_edges.gd").new(); edges.name = "ViewEdges"; add_child(edges)
    for n in ([stage, shade, fx, burst] if opt.get("edges", "0") == "1" else [boss, stage, shade, fx, burst]): n.set_meta("sera_no_view_edges", true)
    if opt.has("lines"): lines = load("res://mega/lines.gd").new(); lines.b = boss; lines.c = self; lines.edges = edges; lines.mode = int(opt.lines); lines.body = opt.get("body", "0") == "1"; lines.name = "Lines"; add_child(lines); lines.setup()
    var layer := CanvasLayer.new(); layer.layer = 50; add_child(layer); hud = load("res://mega/hud.gd").new(); hud.font = load("res://scripts/sera_labo_round_skin.gd").equipment_font()
    hud.c = self; layer.add_child(hud); hud.set_anchors_preset(Control.PRESET_FULL_RECT)
    var late := Node.new(); late.set_script(load("res://mega/late.gd")); late.c = self; add_child(late)
    if opt.has("trace"): var tr := Node.new(); tr.set_script(load("res://mega/trace.gd")); tr.c = self; add_child(tr)
    stage.follow = player
    lock = func(): return Vector3(0, 10, 0)
    for i in 4: await get_tree().physics_frame
    set_physics_process(true); running = true
    begin()
## 台本の再生。操作版(play.gd)はここを差し替える
func begin() -> void:
    var code: GDScript = load(opt.get("code", "res://mega/script_climb.gd"))
    if code == null or not code.can_instantiate(): print("PARSE_FAIL"); get_tree().quit(1); return
    var show = code.new(); show.c = self; show.b = boss; show.fx = fx; add_child(show)
    mobs = load("res://mega/mobs.gd").new(); mobs.c = self; mobs.b = boss; mobs.fx = fx; mobs.set_meta("auto", true); world.add_child(mobs); mobs.setup(); show.play(opt)
func control(_dt: float) -> void: pass
var running := false

# ---- 1コマ
var prof := {}; var prof_t := 0
func lap(k: String) -> void:
    var n := Time.get_ticks_usec(); if k != "": prof[k] = prof.get(k, 0) + n - prof_t
    prof_t = Time.get_ticks_usec()
func _physics_process(_d: float) -> void:
    if not running: return
    lap("")
    lean.transform = Transform3D.IDENTITY
    T += DT; tick_n += 1
    var before := P
    way = Vector3.ZERO; slope = Vector2.ZERO
    control(DT); ticked.emit(); lap("control")
    for q in ctw:
        q.t += DT
        if q.a == null: q.a = cs[q.k]
        cs[q.k] = lerp(q.a, q.b, smoothstep(0.0, 1.0, clampf(q.t / q.d, 0, 1)))
    ctw = ctw.filter(func(q): return q.t < q.d)
    boss.aim_at = W() + Vector3.UP
    boss.advance(DT)
    if mobs != null and opt.get("bot", "") == "" and mobs.has_meta("auto"): mobs.advance(DT)
    if warden != null: (warden.get_parent() as Node3D).transform = boss.transform; warden.advance(DT)
    lap("boss"); fx.advance(DT); lap("fx")
    shade.position = Vector3(boss.position.x, 0.03, boss.position.z)
    _sera(DT); lap("sera")
    _camera(DT); lap("cam")
    if burst: burst.call("advance", DT)
    if act == "strike" and trail_live:
        var seg: PackedVector3Array = rig.call("get_blade_world_segment")
        if seg.size() == 2: trail.call("sample_swing", seg[0], seg[1], float(rig.call("get_clip_time")), DT)
    trail.call("advance", DT, false)
    lap("trail"); finger_t += DT
    if finger in ["tap", "flick"] and finger_t > 0.32: finger = ""
    title_t += DT
    if tick_n % 6 == 0: path_log.append([snappedf(T, 0.01), snappedf(W().x, 0.01), snappedf(W().y, 0.01), snappedf(W().z - boss.advance_z, 0.01)])

## セラの足元(場面の座標)
func W() -> Vector3:
    if carrier != "": return boss.wat(carrier, P)
    return boss.W(P) if on else P
func board(part := "") -> void:       # 乗っている物を変える。場所は変えない
    var w := W(); var l: Vector3 = boss.transform.affine_inverse() * w
    if part == "ground": on = false; carrier = ""; P = w; return
    on = true; carrier = part
    P = l if part == "" else boss_at_inv(part, l)
func boss_at_inv(k: String, l: Vector3) -> Vector3:
    var o: Vector3 = boss.at(k); var bx := Basis(boss.at(k, Vector3.RIGHT) - o, boss.at(k, Vector3.UP) - o, boss.at(k, Vector3.BACK) - o)
    return bx.inverse() * (l - o)

func _sera(dt: float) -> void:
    var here := W(); var aim: Vector3 = lock.call() - here; aim.y = 0
    if aim.length() < 0.3: aim = Vector3(sin(bodyyaw), 0, cos(bodyyaw))
    bodyyaw = lerp_angle(bodyyaw, atan2(aim.x, aim.z), 1.0 - exp(-9.0 * dt))
    if face != Vector3.ZERO: bodyyaw = lerp_angle(bodyyaw, atan2(face.x, face.z), 1.0 - exp(-26.0 * dt))
    aim = Vector3(sin(bodyyaw), 0, cos(bodyyaw)); ghost = maxf(0.0, ghost - dt)
    if act == "" or act == "run":
        var ap: Vector3 = rig.call("v107_move_velocity", way * RUN, RUN, dt, false)
        var pf: Vector3 = rig.call("v107_visual_forward", aim)
        rig.call("set_moving", ap.length_squared() > 0.0025, false, DIRS.local_run_direction(ap, pf, aim), false)
        rig.call("set_run_gait_speed", ap.length()); vel = ap
    else: vel = Vector3.ZERO
    here = W()
    world.position.y = -here.y
    height = lerpf(height, here.y, 0.2)
    player.position = Vector3(here.x, 0, here.z)
    player.global_basis = Basis.looking_at(aim, Vector3.UP)
    rig.call("set_locomotion_head_target", lock.call() + Vector3(0, -here.y, 0), true)
    var g := act == "step" or ghost > 0.0; rig.call("update_motion_afterimages", dt, g, g)
    if finger == "" or finger == "drag":
        if vel.length() > 0.5:
            var f := Vector3(sin(cyaw), 0, cos(cyaw)); var r := f.cross(Vector3.UP); var q := Vector2(vel.dot(r), -vel.dot(f)).normalized()
            finger_dir = finger_dir.lerp(q, 0.2) if finger == "drag" else q; finger = "drag"
        else: finger = ""

## 描く直前だけ、絵を坂に沿わせる(足が坂に付く)
func shear() -> void:
    var at := player.position; var b := Basis(Vector3(1, slope.x, 0), Vector3.UP, Vector3(0, slope.y, 1))
    lean.transform = Transform3D(b, at - b * at)
    mark.position = Vector3(at.x, 0.03, at.z)

# ---- カメラ: 目標を上、セラを下に収める
var crowd := 0.0      # 大きな相手がすぐ前まで来ている度合い(0〜1)。画面が相手の面で埋まらないよう、ゆっくり引く
func crowd_goal() -> float: return 0.0
## 指を置く余白(本人の指示)。セラの足元が画面の上から foot_line() より下へ出ないように、カメラを下へ傾ける。セラの頭と相手の狙う所が HEAD_ROOM より上へ出る所までは傾けない
const FOOT := 0.64; const HEAD_ROOM := 0.22
func foot_line() -> float: return FOOT
var nod := 0.0
func thumb_room(me: Vector3, half: float, dt: float) -> Vector3:
    var u := (caim - cpos) * Vector3(1, 0, 1); var l := maxf(u.length(), 0.01); u /= l; var p := atan2(caim.y - cpos.y, l); var g := me - cpos; var low := atan2(g.y, maxf(g.dot(u), 0.8)) + atan((2.0 * foot_line() - 1.0) * tan(half)); var to := maxf(0.0, p - low)
    var tops := [me + Vector3.UP * 2.3]      # 上へ切らさない所: セラの頭と、相手の狙う所
    if lock_on and lock.is_valid(): tops.append(lock.call())
    for q in tops: var e: Vector3 = q - cpos; var a := e.dot(u); if a > 0.8: to = minf(to, maxf(0.0, p - atan2(e.y, a) + atan((1.0 - 2.0 * HEAD_ROOM) * tan(half))))
    nod = to if dt < 0.0 else lerpf(nod, to, 1.0 - exp(-5.0 * dt)); p = maxf(p - nod * (1.0 - smoothstep(0.0, 1.0, shot_w)), -1.35); return cpos + (u * cos(p) + Vector3.UP * sin(p)) * caim.distance_to(cpos)
func _camera(dt: float) -> void:
    fx.eye = cpos; var me := W(); var tg: Vector3 = cam_at.call() if cam_at.is_valid() else lock.call(); var d := tg - me; d.y = 0
    if d.length() > 0.6:
        var want := atan2(d.x, d.z) + deg_to_rad(cs.yaw)
        cyaw = want if cut else lerp_angle(cyaw, want, 1.0 - exp(-3.2 * dt))
    var f := Vector3(sin(cyaw), 0, cos(cyaw)); var r := f.cross(Vector3.UP)
    crowd = crowd_goal() if cut else lerpf(crowd, crowd_goal(), 1.0 - exp(-2.6 * dt))
    var pos: Vector3 = me - f * (float(cs.r) + 3.4 * crowd) + Vector3.UP * (float(cs.h) + 1.3 * crowd) + r * float(cs.x)
    pos = cam_keep(pos)
    if room.size != Vector3.ZERO:
        var q: Vector3 = boss.transform.affine_inverse() * pos; q = q.clamp(room.position, room.end)
        if room.size.x > 15.0: var over := maxf(-6.6 - q.z, q.z - 10.4); var lim := 8.0 - maxf(over, 0.0) * 0.806; q.x = clampf(q.x, -lim, lim)      # 核の部屋の四隅。立っている臓器の中へ入らない
        pos = boss.transform * q
    else: pos = arm_fit(pos, me, dt)
    var aim: Vector3 = (me + f * float(cs.ahead) + Vector3.UP * float(cs.up)).lerp(tg, cs.w)
    if room.size == Vector3.ZERO: aim = aim.lerp(me + Vector3.UP * 1.3, clampf((0.92 - arm.x) * 1.5, 0.0, 0.75))      # 腕が縮んだ時は、セラを画面の中に残す
    aim = cam_aim(pos, me, aim)
    var fov: float = cs.fov
    shot_w = move_toward(shot_w, shot_goal, dt * shot_rate)
    if shot_w > 0.0 and not shot.is_empty():
        var q := smoothstep(0.0, 1.0, shot_w); var e: Array = shot.call.call(T - float(shot.t))
        pos = pos.lerp(e[0], q); aim = aim.lerp(e[1], q); fov = lerpf(fov, e[2], q)
    # 演出の画へ移る間は、追いかける遅れを少しずつ0へ減らす。終わりぎわに一度で0にすると、残りの距離を1コマで跳んで、カクッと見える
    cpos = cpos.lerp(pos, 1.0 if cut else lerpf(1.0 - exp(-float(cs.k) * 1.6 * dt), 1.0, shot_w)); caim = caim.lerp(aim, 1.0 if cut else lerpf(1.0 - exp(-7.0 * dt), 1.0, shot_w)); var look := thumb_room(me, deg_to_rad(cam.fov) * 0.5, -1.0 if cut else dt); cut = false
    var sk: float = boss.jar * 0.35; var j := Vector3(sin(T * 61.0), sin(T * 53.0 + 1.0), 0) * sk
    cam.fov = fov
    cam.look_at_from_position(cpos + j + Vector3.UP * world.position.y, look + j * 0.6 + Vector3.UP * world.position.y)
    cam.v_offset = 2.0 * cpos.distance_to(me) * tan(deg_to_rad(fov) * 0.5) * fx.jolting(dt)
    var up := Vector3.UP * world.position.y; var far_ := clampf(cpos.distance_to(caim), 6.0, 46.0); var mid := cpos + (caim - cpos).normalized() * far_ * 0.85
    if room.size == Vector3.ZERO or stage.visible: sun_map.look(mid + up, snappedf(clampf(far_ * 2.0 + 10.0, 34.0, 96.0), 6.0), key)
    else: var g_: Vector3 = warden.position if warden != null else Vector3(0, 5, 9); var to_: Vector3 = Vector3(0, 5.0, 2) - (g_ + Vector3.UP * 3.0); sun_map.look(boss.W(Vector3(0, 8, 3)) + up, 32.0, (boss.global_transform.basis * (to_ if to_.length() > 3.4 else to_ + Vector3(0, -2, 0))).normalized(), 1.0 if warden != null else 0.0, 60.0)      # 床の円から見上げる光。相手の影が、奥の壁に大きく落ちる
    var see := cam.global_transform.affine_inverse() * (player.position + Vector3.UP * 1.15)
    RenderingServer.global_shader_parameter_set("mega_me", Vector4(see.x, see.y, see.z, 1.0 if shot_w < 0.5 else 0.0))
    var fp := show_face(); see = cam.global_transform.affine_inverse() * (fp + Vector3.UP * world.position.y); RenderingServer.global_shader_parameter_set("mega_face", Vector4(see.x, see.y, see.z, 1.0 if fp != Vector3.ZERO and shot_w < 0.5 else 0.0))
    thru.step(cam.global_position, player.position + Vector3.UP * 1.15, fp + Vector3.UP * world.position.y if fp != Vector3.ZERO else Vector3.INF, shot_w < 0.5, [boss, warden])
## 壁の中へ入らないカメラ(恒久の決まり: カメラの場所を、壁に当たったコマだけ直接書き換えない。1コマおきに出たり入ったりして画面が震える)。
## セラからカメラまでを1本の腕と見て、少し先に行く所まで先に調べ、上へ逃げる分と縮める分を決める。どちらも、ばねで滑らかに追う
var arm := Vector2(1.0, 0.0); var arm_v := Vector2.ZERO; var arm_to := Vector2(1.0, 0.0); var arm_t := 0.0; var arm_way := Vector3.ZERO; var arm_was := Vector3.ZERO      # arm_way=セラの動く速さ(機体の座標)
const RISES := [0.0, 0.9, 1.8, 2.8]
func arm_free(h: Vector3, to: Vector3, up: float) -> float:
    var a := h + Vector3.UP * up; var o: Vector3 = boss.arms.outside(a, to); return 1.0 if o == a else clampf(o.distance_to(to) / maxf(a.distance_to(to), 0.1), 0.0, 1.0)
func arm_fit(pos: Vector3, me: Vector3, dt: float) -> Vector3:
    var iv: Transform3D = boss.transform.affine_inverse(); var to: Vector3 = iv * (me + Vector3.UP * 1.5); var h: Vector3 = iv * pos; arm_way = arm_way.lerp((iv.basis * (me - arm_was) / maxf(dt, 0.001)).limit_length(6.0) if not cut else Vector3.ZERO, 1.0 - exp(-10.0 * dt)); arm_was = me; var r := (iv.basis * Vector3(cos(cyaw), 0, -sin(cyaw))) * 0.5; var best := Vector2(0.0, 0.0)
    # 静止時は前方予測の2本が中央と重なる。
    var probes := [Vector3.ZERO, r, -r] if arm_way.is_zero_approx() else [Vector3.ZERO, arm_way * 0.22, arm_way * 0.45, r, -r]
    for u in RISES:
        var f := 1.0
        for q in probes: f = minf(f, arm_free(h + q, to + (q if q != r and q != -r else Vector3.ZERO), u)); if f <= best.x + 0.04: break
        if f > best.x + 0.04: best = Vector2(f, u)
        if best.x > 0.97: break
    if best.x > 0.97: best.x = 1.0
    if cut: arm = best; arm_to = best; arm_v = Vector2.ZERO; arm_t = 0.0
    if best.x < arm_to.x - 0.01 or best.y > arm_to.y + 0.01: arm_to = Vector2(minf(best.x, arm_to.x) if best.y <= arm_to.y else best.x, best.y); arm_t = 0.45      # 狭くなる時はすぐ。広くなる時は、少し待ってからゆっくり
    elif arm_t > 0.0: arm_t -= dt
    else: arm_to = best
    var w := Vector2(9.0 if arm_to.x < arm.x else 3.2, 7.0 if arm_to.y > arm.y else 2.6)
    for i in 2: arm_v[i] += ((arm_to[i] - arm[i]) * w[i] * w[i] - 2.0 * w[i] * arm_v[i]) * dt; arm[i] += arm_v[i] * dt
    return boss.transform * (to + (h + Vector3.UP * arm.y - to) * arm.x)
func cam_keep(p: Vector3) -> Vector3: return p      # 壁の中へ入れない(操作版で使う)
func cam_aim(_p: Vector3, _me: Vector3, a: Vector3) -> Vector3: return a
func show_face() -> Vector3: return Vector3.ZERO
func camto(d: Dictionary, sec := 0.9) -> void:
    for k in d:
        ctw = ctw.filter(func(q): return q.k != k)
        ctw.append({"k": k, "a": null, "b": float(d[k]), "t": 0.0, "d": maxf(sec, 0.001)})
func film(f: Callable, rate := 1.6) -> void: shot = {"call": f, "t": T}; shot_goal = 1.0; shot_rate = rate; if rate > 50.0: shot_w = 1.0; cut = true
func game_cam(rate := 1.3) -> void: shot_goal = 0.0; shot_rate = rate; if rate > 50.0: shot_w = 0.0; cut = true
func lock_screen_point() -> Vector3: return lock.call() + Vector3.UP * world.position.y

func aim_lock(f: Callable, name_ := "", hp := -1.0, on_ := true, from := Callable()) -> void: lock = f; cam_at = from; lock_name = name_; lock_hp = hp; lock_on = on_
func scene(no: String, t: String, h := "") -> void:
    title_no = no; title = t; hint = h; title_t = 0.0; marks.append([snappedf(T, 0.01), no, t]); print("MARK ", snappedf(T, 0.01), " ", no, " ", t)
func press(kind: String, dir := Vector2.ZERO) -> void: finger = kind; finger_dir = dir; finger_t = 0.0

# ---- 動き(台本から呼ぶ)
func wait(sec: float) -> void:
    var t := 0.0
    while t < sec - DT * 0.5: await ticked; t += DT
func until(f: Callable, limit := 20.0) -> void:
    var t := 0.0
    while not f.call() and t < limit: await ticked; t += DT
## 道順に沿って走る。pts は今の座標系(機体・部品・地面)
func run(pts: Array, stop := true, limit := 30.0) -> void:
    act = "run"; var t := 0.0
    for i in pts.size():
        var a := P; var b: Vector3 = pts[i] if pts[i] is Vector3 else pts[i].call(); var fl := Vector2(b.x - a.x, b.z - a.z); var full := maxf(fl.length(), 0.01)
        var last := i == pts.size() - 1
        while t < limit:
            b = pts[i] if pts[i] is Vector3 else pts[i].call()
            var to := Vector3(b.x - P.x, 0, b.z - P.z); var l := to.length()
            if l < (0.32 if last and stop else 0.42): break
            var rise := (b.y - a.y) / full
            # 前のコマの速さで進める(速さの立ち上がりは本編の脚の処理が決める)
            var v := vel * DT
            P += Vector3(v.x, 0, v.z) if carrier == "" else Vector3(v.x, 0, v.z)
            var left := Vector2(b.x - P.x, b.z - P.z).length()
            P.y = lerpf(b.y, a.y, clampf(left / full, 0, 1))
            var u := to / l; way = u / sqrt(1.0 + rise * rise)
            slope = Vector2(u.x, u.z) * rise
            t += DT; await ticked
    if stop:
        for i in 14:
            var v := vel * DT; P += Vector3(v.x, 0, v.z) * 0.8; await ticked
    act = "" if stop else act
func stick_dir(w: Vector3) -> Vector2:
    var f := Vector3(sin(cyaw), 0, cos(cyaw)); var r := f.cross(Vector3.UP); return Vector2(w.dot(r), -w.dot(f)).normalized()
## フリック1回=4m、0.27秒
func step(to: Vector3, lift := 0.0) -> void:
    var a := P; var d := to - a; d.y = 0; var u := d.normalized()
    act = "step"; press("flick", stick_dir(u)); snd("step", 0.8)
    var aim := Vector3(sin(bodyyaw), 0, cos(bodyyaw))
    rig.call("start_omni_step", DIRS.local_run_direction(u, aim, aim)); rig.call("spawn_step_launch_flare", u, 0.05)
    var n := int(round(maxf(d.length(), 2.0) / 15.0 / DT)) + 5
    for i in n:
        var f := float(i + 1) / n; f = 1.0 - pow(1.0 - f, 1.9)
        P = a.lerp(to, f); P.y = lerpf(a.y, to.y, f) + lift * 4.0 * f * (1.0 - f); await ticked
    rig.call("finish_side_step", false); act = ""
## 低い段は自動で跳び乗る
func hop(to, h := 0.7, sec := 0.5, land := 0.12) -> void:
    var a := P; act = "jump"; rig.call("start_jump"); var n := int(sec / DT)
    for i in n:
        var f := float(i + 1) / n; var b: Vector3 = to if to is Vector3 else to.call()
        rig.call("set_jump_progress", f); P = a.lerp(b, f); P.y = lerpf(a.y, b.y, f) + h * 4.0 * f * (1.0 - f); await ticked
    rig.call("start_landing"); snd("foot", 0.9)
    n = int(land / DT)
    for i in n: rig.call("set_landing_progress", float(i + 1) / n); await ticked
    rig.call("finish_jump", false, false); act = ""
## タップ: 追撃ブーストで寄って、連続で斬る
func attack(to, hits: Array, on_hit: Callable, hold := 0.10) -> void:
    press("tap"); act = "dash"; rig.call("start_melee_approach"); snd("boost", 0.7)
    var a := P; var g: Vector3 = to if to is Vector3 else to.call(); var n := maxi(4, int(ceil(a.distance_to(g) / 11.5 / DT)))
    for i in n: g = to if to is Vector3 else to.call(); P = a.lerp(g, float(i + 1) / n); await ticked
    act = "strike"
    var clips := ["melee1", "Melee2", "Melee3"]; var hit := [0.17, 0.17, 0.35]; var out := [0.31, 0.31, 0.64]; var off := [0.012, 0.012, 0.18]
    for i in hits.size():
        var k: int = hits[i]
        if i > 0: press("tap")
        rig.call("start_strike", clips[k]); trail.call("begin_swing", off[k]); trail_live = true; snd("swing", 0.5)
        var done := false; var t := 0.0
        while t < out[k]:
            t += DT
            if not done and t >= hit[k]:
                done = true; var p: Vector3 = lock.call(); burst.call("start_burst", p, Vector3.RIGHT); fx.shards(p, 4, 0.16, 6.0); snd("hit%d" % (k + 1), 1.0); on_hit.call(i, k)
                boss.s.shake = maxf(boss.s.shake, 0.18 if k < 2 else 0.38)
            if to is Callable: P = to.call()
            await ticked
        trail.call("finish_swing")
    trail_live = false
    for i in int(hold / DT):
        if to is Callable: P = to.call()
        await ticked
    trail.call("stop_swing"); rig.call("finish_attack", false, false, false); act = ""
func guard(sec: float, blocks: Array) -> void:
    press("hold"); act = "guard"; rig.call("start_guard"); var t := 0.0; var k := 0
    while t < sec:
        t += DT; finger = "hold"
        if k < blocks.size() and t >= blocks[k]:
            k += 1; rig.call("trigger_guard_reaction"); var f := Vector3(sin(bodyyaw), 0, cos(bodyyaw)); burst.call("start_burst", W() + f * 0.6 + Vector3.UP * 1.2, Vector3.UP); snd("guard", 0.9)
        await ticked
    rig.call("finish_guard"); act = ""; finger = ""
