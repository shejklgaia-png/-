extends Node3D
## パイルドライバーと、二段の工事床の試し場。戦闘ではない(体力、被ダメージ、勝敗は無い)。動き、杭の先に乗る仕組み(hop, ride, fling)、落下と場外の検査を、戦闘を作る時に写して使うためのもの。
## 開き方(本編の写しで .gdignore を消してから): godot res://piledriver_gate/piledriver_trial.tscn -- plan=ride1。検査: --headless で plan=test(でたらめな操作)か plan=ride(乗れるかの試し) sec=600 seed=1。
## セラの体、走り、ステップ、跳び、斬り、吹っ飛びは本編のもの(sera_rig)。セラは高さ0に置き、世界の方を下げる(climb.gd と同じやり方)。
const SERA = preload("res://scripts/sera_rig.gd"); const DIRS = preload("res://scripts/sera_motion_direction.gd"); const Cel = preload("res://scripts/sera_fullbody_material_preview.gd")
const Map = preload("res://piledriver_gate/piledriver_map.gd"); const Fx = preload("res://mega/fx.gd"); const Blow = preload("res://scripts/sera_blowback.gd")
const RUN := 4.0625; const DT := 1.0 / 60.0; const LIFT := 0.36
var opt := {"out": "", "plan": "climb", "sec": "8", "seed": "1", "step": "2"}
var world := Node3D.new(); var lean := Node3D.new(); var player: CharacterBody3D; var rig: Node3D; var fx: Node3D; var cam := Camera3D.new(); var stage: Node3D; var trail: Node3D; var burst: Node3D; var shade: MeshInstance3D; var mark: MeshInstance3D
var boss: Node3D; var ap: AnimationPlayer; var bones := {}; var gash_: Node3D; var offs := Vector3.ZERO; var clip := "IdleH"; var ct := 0.0; var form := "H"; var queue: Array = []; var hold := 0.0
var T := 0.0; var tick_n := 0; var P := Vector3(0, 0, 9); var surf := "gnd"; var B := Vector2.ZERO      # B=橋の上の場所
var act := ""; var at := 0.0; var D := {}; var vel := Vector3.ZERO; var way := Vector3.ZERO; var slope := Vector2.ZERO; var bodyyaw := PI; var face := Vector3.ZERO; var ghost := 0.0; var trail_live := false
var stick := Vector3.ZERO; var flick := Vector3.ZERO; var tap := false; var safe := 0.0; var shake := 0.0
var map := Map.new(); var log := []; var count := {}; var bad := []; var running := false; var frame_no := 0; var cpos := Vector3.ZERO; var caim := Vector3.ZERO; var cyaw := PI; var cut := true; var test := false; var bot := RandomNumberGenerator.new(); var bot_t := 0.0; var script_ := []; var view := "follow"
var bp := Vector3(0, 0, -14); var byaw := 0.0; var bspd := 0.0; var bpit := 0.0; var roll := [0.0, 0.0]; var go := {}; var slide := 0.0; var SL := 0.0; var deckshot := false; var stats := [0, 0, 0, 0, 0]; var last_y := 0.0; var stay_sec := 1.1; var stuck := 0.0; var pulling := false; var tip0 := Vector3.ZERO; var tipv := Vector3.ZERO; var trial := {}; var flight := []; var dip := 0.0; var glint: Node3D; var bell := AudioStreamPlayer.new();  var way_t := 0.0; var way_l := []
func add(k: String) -> void: count[k] = count.get(k, 0) + 1
func put(path: String) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(path, st); var m: Node3D = doc.generate_scene(st, 60, false, false)
	for q in m.find_children("*", "MeshInstance3D", true, false):
		Cel.apply_imported_character_surfaces(q)
		if q.skin != null: q.set_meta(&"sera_outline_share_skin", true)
	return m
var look: Node
func raw(path: String) -> Node3D: var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(ProjectSettings.globalize_path(path), st); return doc.generate_scene(st, 60, false, false)
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	test = opt.plan in ["test", "ride"]; stay_sec = float(opt.get("stay", "1.1")); bot.seed = int(opt.seed); process_physics_priority = -100
	set_meta("sera_quad_lazy_loadout", true)
	var we := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 0.60; we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -24, 0); sun.light_energy = 1.7; add_child(sun); add_child(world); add_child(lean)
	if opt.get("plain", "0") == "1": env.background_color = Color("#70899a"); env.ambient_light_color = Color("bbc9e1"); sun.light_color = Color("e3ecff")
	else:
		var area = load("res://scripts/sera_battle_areas.gd"); stage = load("res://scripts/sera_battle_stage.gd").new(); stage.build(area.area("works"), 6); stage.tint(env, sun); stage.position.y = -LIFT; world.add_child(stage)
		var floor_ := raw("res://piledriver_gate/STAGE_TWO_DECK.glb"); assert(load("res://piledriver_gate/piledriver_stage.gd").dress(floor_)); world.add_child(floor_)
	boss = raw("res://piledriver_gate/PILEDRIVER.glb"); look = load("res://piledriver_gate/piledriver_look.gd").attach(boss); assert(look != null); world.add_child(boss); ap = boss.find_child("AnimationPlayer", true, false); ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	gash_ = put(ProjectSettings.globalize_path("res://piledriver_gate/GASH.glb")); gash_.visible = false; world.add_child(gash_)
	fx = Fx.new(); world.add_child(fx); fx.dust_col = Color("aeb4b4"); fx.chip_cs = [Color("6d777b"), Color("8d9698"), Color("4a5458"), Color("a9b1b2")]; fx.ground = func(p: Vector3) -> float: return Map.hy(Vector2(p.x, p.z)) if Map.inside(Vector2(p.x, p.z), 0.0) else -LIFT
	player = CharacterBody3D.new(); player.name = "Player"; player.set_meta("sera_player_outline", true); lean.add_child(player)
	rig = SERA.new(); rig.set_meta("wr05_fps", 60.0); rig.name = "SeraRig"; rig.set_meta("sera_combat_neck_fit", true); rig.position.y = 0.195; player.add_child(rig); rig.call("enable_v107_locomotion"); rig.add_child(load("res://scripts/sera_far_side.gd").new())
	var gear: RefCounted = rig.equipment_handler
	for q in ["head", "torso", "arms", "legs"]: gear.call("select_part", q, "WHT", false)
	gear.call("select_part", "weapon_r", "AMB", false); gear.call("select_part", "weapon_l", "AMB", false)
	mark = blob(Vector2(2.4, 2.4), Vector2(6.2, 6.2), Vector2(0.4, 0.4), 0.5); lean.add_child(mark); shade = blob(Vector2(9, 9), Vector2(1.6, 1.6), Vector2(2.9, 2.9), 0.42); world.add_child(shade)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.far = 420.0; cam.near = 0.1; add_child(cam); cam.make_current()
	burst = load("res://scripts/hit_burst.gd").new(); world.add_child(burst); burst.set("view_camera", cam); burst.set("target_node", boss)
	trail = load("res://scripts/sword_trail.gd").new(); add_child(trail)
	for q in [["view_camera", cam], ["target_node", boss], ["player_node", player], ["rig_node", rig]]: trail.set(q[0], q[1])
	trail.call("attach_to_rig", rig)
	glint = load("res://piledriver_gate/piledriver_glint.gd").new(); world.add_child(glint)
	bell.stream = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes("res://mega/snd/clank.snd")); bell.volume_db = -9.0; bell.pitch_scale = 1.25; add_child(bell)
	var edges: Node = load("res://scripts/sera_view_edges.gd").new(); edges.name = "ViewEdges"; add_child(edges)
	for n in [stage, shade, mark, fx, burst]: if n != null: n.set_meta("sera_no_view_edges", true)
	fx.me = func(): return P
	for q in fx.slams: q.name = "SlamEffect%d" % q.get_index(); q._dust.name = "EffectDust"; q._chips.name = "EffectChips"      # 名前に ground が入ると、輪郭線の処理が床と間違える
	place(); for i in 90: pose("Pull", i / 60.0); bmk.append((bone("Crad").affine_inverse() * bone("Pile").origin).y)
	var b0 := bmk[0]; for i in 90: bmk[i] += -3.8 - b0
	pose("IdleH", 0.0)
	for i in 4: await get_tree().physics_frame
	plan(); place(); view = opt.get("view", view); running = true
	if opt.out != "" or test: record()
func blob(size: Vector2, h: Vector2, pad: Vector2, k: float) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = size; m.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://mega/ground_shade.gdshader")
	sm.set_shader_parameter("half_size", h); sm.set_shader_parameter("pad", pad); sm.set_shader_parameter("strength", k); m.material_override = sm; m.position.y = 0.03; m.set_meta("sera_no_view_edges", true); return m
func record() -> void:
	var n := int(float(opt.sec) * 60.0); var st := int(opt.step); set_physics_process(false)
	if test:
		for i in n:
			tick()
			if i % 1200 == 0: await get_tree().process_frame
		print("RESULT ", JSON.stringify({"sec": opt.sec, "seed": opt.seed, "count": count, "cam": stats, "gap": flight.reduce(func(a, q): return minf(a, q[3]), 9.0), "air": [flight.reduce(func(a, q): return maxf(a, q[0]), 0.0), flight.reduce(func(a, q): return minf(a, q[1]), 99.0), flight.reduce(func(a, q): return maxf(a, q[1]), 0.0), flight.reduce(func(a, q): return minf(a, q[2]), 99.0)], "bad": bad.size(), "first": bad.slice(0, 6)})); get_tree().quit(); return
	for i in n:
		RenderingServer.render_loop_enabled = i % st == st - 1; tick(); await get_tree().process_frame
		if i % st == st - 1:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%04d.png" % [opt.out, frame_no]); frame_no += 1
	print("saved ", frame_no, " cam ", stats, " feet ", feet, " bad ", bad.size(), " ", JSON.stringify(count)); get_tree().quit()
# ================= ボス
func pose(c: String, t: float) -> void:
	if ap.current_animation != c: ap.play(c)
	ap.seek(minf(t, ap.get_animation(c).length - 0.0001), true); ap.advance(0.0); belt()
## 履帯の板: 4こまのうち1つだけを出す。roll=進んだ距離
const PITCH := 0.23015; var blt := []
func belt() -> void:
	if blt.is_empty():
		for a in ["L", "R"]: for k in 4: blt.append(boss.find_child("Blt%s%d" % [a, k], true, false))
	for i in 8: (blt[i] as Node3D).scale = Vector3.ONE * (1.0 if int(floorf(fposmod(roll[i / 4], PITCH) / PITCH * 4.0)) % 4 == i % 4 else 0.0001)
func place() -> void: boss.transform = Transform3D(Basis(Vector3.UP, byaw) * Basis(Vector3.RIGHT, bpit), bp)
func fwd() -> Vector3: return Vector3(sin(byaw), 0, cos(byaw))
## 刺さっている鉄骨を、櫓から送り出した分だけ、鉄骨の向きへずらす
func ship() -> void:
	var s := slide + (0.11 * sin(clampf(1.0 - dip / 0.22, 0, 1) * PI) if dip > 0.0 else 0.0)      # 乗った重みで、わずかに沈む
	if s > 0.0001: var n: Node3D = boss.find_child("Pile", true, false); n.global_position += -n.global_basis.y.normalized() * s
func bone(n: String) -> Transform3D:
	if not bones.has(n):
		var sk: Skeleton3D = boss.find_child("*Skeleton*", true, false); bones[n] = [sk, sk.find_bone(n)] if sk != null and sk.find_bone(n) >= 0 else [boss.find_child(n, true, false), -1]
	var q: Array = bones[n]; var g: Transform3D = (q[0] as Node3D).global_transform * (q[0].get_bone_global_pose(q[1]) if q[1] >= 0 else Transform3D.IDENTITY); return world.global_transform.affine_inverse() * g
func start(c: String) -> void: clip = c; ct = 0.0; log.append([snappedf(T, 0.01), c])
const NEXT := {"ToHuman": "IdleH", "ToTank": "IdleT", "Pull": "IdleH", "Fire": "IdleT", "Leap": "IdleH"}
# 戦車が回る輪: 広場の手前から、西の坂を上り、上の床を回って、東の坂を下りる
const LOOP := [Vector2(-8, 16.2), Vector2(-13.6, 16.0), Vector2(-15.2, 12.6), Vector2(-15.2, 6.0), Vector2(-15.2, 0.0), Vector2(-15.0, -7.5), Vector2(-12.6, -12.6), Vector2(-6.5, -14.4), Vector2(0, -14.6), Vector2(7.0, -14.2), Vector2(12.8, -12.4), Vector2(14.4, -7.0), Vector2(14.4, 0.0), Vector2(14.3, 6.5), Vector2(12.6, 11.4), Vector2(7.5, 14.8), Vector2(0, 16.2)]
const SPOTS := [[Vector2(0, -17.25), 0.0], [Vector2(-5.5, -17.25), 0.0], [Vector2(5.5, -17.25), 0.0], [Vector2(-18.25, -2.5), PI / 2]]      # 上の床で、縁の先へ鉄骨を渡せる立ち位置
const LOWS := [Vector2(0, 2), Vector2(-4, 6), Vector2(5, 7), Vector2(2, -2)]
var ring := PackedVector2Array(); var rlen := PackedFloat32Array()
func build_ring() -> void:
	var n := LOOP.size()
	for i in n:
		for k in 16: ring.append((LOOP[i] as Vector2).cubic_interpolate(LOOP[(i + 1) % n], LOOP[(i - 1 + n) % n], LOOP[(i + 2) % n], k / 16.0))
	var s := 0.0
	for i in ring.size(): rlen.append(s); s += ring[i].distance_to(ring[(i + 1) % ring.size()])
	rlen.append(s)
## 引き戻し。reel=抜き始めてから巻き取った長さ: ためてから加速し、一番速い所で自機が離れる。bm_back=そのうち、櫓の動きが受け持つ分
const PULL_D := 0.20; const PULL_L := 0.66; const PREP_L := 1.9; const VMAX := 11.0; const RISE := 0.46; const GO_D := 0.80; const GO_L := 0.85
func reel(t: float) -> float: var x := maxf(0.0, t - PULL_D); return VMAX * (x * x / (2.0 * RISE) if x < RISE else x - RISE * 0.5)
func bm_back(t: float) -> float: return 3.8 + bm_at(t)
var bmk := PackedFloat32Array()
func bm_at(t: float) -> float: var x := clampf(t * 60.0, 0, bmk.size() - 1.001); return lerpf(bmk[int(x)], bmk[int(x) + 1], fposmod(x, 1.0))
func on_ring(s: float) -> Vector2:
	var L := rlen[-1]; s = fposmod(s, L); var i := clampi(rlen.bsearch(s) - 1, 0, ring.size() - 1); return ring[i].lerp(ring[(i + 1) % ring.size()], (s - rlen[i]) / maxf(0.001, rlen[i + 1] - rlen[i]))
func ring_at(p: Vector2) -> float:
	var b := 0.0; var bd := INF
	for i in ring.size(): var d := ring[i].distance_squared_to(p) + (900.0 if absf(Map.hy(ring[i]) - Map.hy(p)) > 0.3 else 0.0); if d < bd: bd = d; b = rlen[i]
	return b
func aimyaw(to: Vector2) -> float: var d := to - Map.xz(bp); return atan2(d.x, d.y)
func turn(to: float, rate: float, dt: float) -> void:
	var d := wrapf(to - byaw, -PI, PI); var s := clampf(d, -rate * dt, rate * dt); byaw += s; roll[0] -= s * 2.68; roll[1] += s * 2.68
func hitpoint(ahead: float) -> Vector2: return Map.xz(bp) + Vector2(sin(byaw), cos(byaw)) * ahead
func run_to(s1: float) -> void: go = {"s": ring_at(Map.xz(bp)), "e": 0.0, "v": 0.0}; go.e = go.s + s1; start("RunT")
func leap_to(q: Vector2, yaw: float) -> void: go = {"a": bp, "b": Vector3(q.x, Map.hy(q), q.y), "y0": byaw, "y1": byaw + wrapf(yaw - byaw, -PI, PI)}; start("Leap")
func brain(dt: float) -> void:
	if ring.is_empty(): build_ring()
	var was := ct; var lvl := clip == "Drive" and not deckshot and ct > 1.45 and ct < 2.2; ct += dt * (1.5 if lvl else PREP_L if clip == "Pull" and not deckshot and ct < PULL_L else 1.0); stuck += dt; var ln: float = ap.get_animation(clip).length if clip != "Hold" else 9999.0; bspd = 0.0
	if clip == "Drive":
		deckshot = Map.hy(hitpoint(8.7)) < bp.y - 1.0
		if was < 1.40 and ct >= 1.40: pose("Drive", 1.40); slam() if not deckshot else edge_clank()
		if deckshot:
			if was < 1.40 and ct >= 1.40: SL = 4.2
			slide = SL * clampf((ct - 1.78) / 0.12, 0, 1) if ct < 2.13 else SL + 0.35 * clampf((ct - 2.13) / 0.06, 0, 1)
			if was < 1.90 and ct >= 1.90: pose("Drive", ct); ship(); slam()
			if was < 2.16 and ct >= 2.16: drive()
		else:
			for q in [1.78, 2.16]: if was < q and ct >= q: drive()
		if ct >= 2.24 and stuck >= stay_sec - (PULL_D if deckshot else PULL_L / PREP_L): start("Pull")
		elif ct >= ln: ct = ln - 0.001
	elif clip == "Pull":
		var p0 := PULL_D if deckshot else PULL_L
		if was < p0 and ct >= p0: drop()
		if deckshot: slide = clampf(SL + 0.35 - reel(ct) + bm_back(ct), 0.0, SL + 0.35)
		if was < p0 + 0.10 and ct >= p0 + 0.10: out()
		for q in [[1.50, 1.2], [2.12, 0.62]]:
			if was < q[0] and ct >= q[0]: fx.dust(boss.transform * Vector3(1.45, 0, q[1] + 0.5), 1.0, 6); shake = maxf(shake, 0.22)      # 左足を置く、引いて構え直す
		if ct >= ln: slide = 0.0; start("IdleH")
	elif clip == "Fire":
		if was < 1.20 and ct >= 1.20: pose("Fire", 1.20); slam()
		if was < 2.80 and ct >= 2.80: drop()
		if was < 3.30 and ct >= 3.30: out()
		if ct >= ln: start("IdleT")
	elif clip == "RunT":
		if ct >= ln: ct -= ln
		var rest: float = go.e - go.s; go.v = move_toward(go.v, minf(9.0, sqrt(maxf(0.0, 2.0 * 7.0 * rest)) + 0.25), 9.0 * dt); var st: float = go.v * dt; var q := Map.xz(bp); var to := on_ring(go.s + 2.2); var yaw := atan2(to.x - q.x, to.y - q.y); var off := absf(wrapf(yaw - byaw, -PI, PI)); turn(yaw, 2.1, dt); st *= clampf(1.25 - off * 1.4, 0.0, 1.0)
		q += (to - q).normalized() * st; go.s = maxf(go.s, ring_near(q, go.s)); bp = Vector3(q.x, 0, q.y); for i in 2: roll[i] += st
		bspd = st / dt; if tick_n % 5 == 0 and bspd > 3.0 and not test: for k in [-2.6, 2.6]: fx.dust(bp + fwd() * -1.6 + fwd().cross(Vector3.UP) * k, 0.8, 3)
		if go.e - go.s < 0.15 or (rest < 1.0 and go.v < 0.4): start("IdleT")
	elif clip == "Leap":
		var f := clampf((ct - 0.50) / 0.60, 0, 1); var a: Vector3 = go.a; var b: Vector3 = go.b; bp = a.lerp(b, f); bp.y += (1.0 + 0.10 * a.distance_to(b)) * 4.0 * f * (1.0 - f) + maxf(0.0, absf(b.y - a.y) - 1.0) * 0.35 * sin(f * PI); byaw = lerp_angle(go.y0, go.y1, smoothstep(0.30, 1.05, ct))
		if was < 0.50 and ct >= 0.50: shake = maxf(shake, 0.4); fx.dust(a, 1.8, 10)
		if was < 1.10 and ct >= 1.10: land_hit()
		if ct >= ln: byaw = go.y1; start("IdleH")
	elif clip in NEXT:
		if clip == "ToTank" and was < 0.75 and ct >= 0.75: shake = 0.6; for q in [-2.7, 2.7]: fx.dust(bp + fwd().cross(Vector3.UP) * q, 1.7, 9)
		if clip == "ToHuman" and was < 1.45 and ct >= 1.45: shake = 0.3; for q in [-1.4, 1.4]: fx.dust(bp + fwd().cross(Vector3.UP) * q + fwd() * 0.5, 1.1, 6)
		if ct >= ln: start(NEXT[clip])
	elif ct >= ln: ct -= ln
	if clip in ["IdleT", "ToHuman"] and not go.has("fix"): turn(aimyaw(Map.xz(P)), 1.5, dt)
	if clip in ["IdleH", "IdleT"]:
		if not queue.is_empty() and ct >= float(queue[0][1]): act_boss(queue.pop_front())
		elif test and bot.randf() < dt * 1.2: choose()
	if clip in ["IdleH", "Drive", "Hold", "Pull"]: form = "H"
	elif clip in ["IdleT", "RunT", "Fire"]: form = "T"
	if clip != "Leap": var f3 := fwd() * 1.9; var yf := Map.hy(Map.xz(bp + f3)); var yb := Map.hy(Map.xz(bp - f3)); var flat := clip != "RunT" and clip != "IdleT" and clip != "ToTank"; bp.y = Map.hy(Map.xz(bp)) if flat or absf(yf - yb) > 1.6 else (yf + yb) * 0.5; bpit = 0.0 if flat or absf(yf - yb) > 1.6 else lerpf(bpit, -atan2(yf - yb, 3.8), 1.0 - exp(-12.0 * dt))
	else: bpit = 0.0
	place(); pose(clip, fposmod(ct, 0.9) if clip == "Hold" else ct); ship(); var tk := form == "T" or clip in ["ToTank", "ToHuman"]; var front := 3.9 if (clip == "Drive" and ct > 1.2) or (clip == "Pull" and ct < 1.35) else 2.6; var pv := bone("Pelvis").origin; map.boss = {"p": Vector3(bp.x, bp.y, bp.z) + fwd() * (-0.9 if tk else (front - 1.6) * 0.5), "u": Map.xz(fwd()), "h": Vector2(3.35, 2.9) if tk else Vector2(2.5, (front + 1.6) * 0.5)}
	map.bridge = bone("Pile"); if map.laid: map.measure(top()); seat = map.S1 - 0.30
	var tip := map.on_bridge(Vector2(Map.MID, seat)); tipv = (tip - tip0) / dt; tip0 = tip
func ring_near(q: Vector2, s0: float) -> float:
	var b := s0; var bd := INF
	for k in 12: var d := on_ring(s0 + k * 0.05).distance_to(q); if d < bd: bd = d; b = s0 + k * 0.05
	return b
var seat := 5.0      # 乗る所: 鉄骨の先の、床のすぐ上
func top() -> float: return map.to_bridge(bone("Ram").origin).y + 1.04 if slide < 0.5 else -3.15 + 0.55
func act_boss(q: Array) -> void:
	hold = q[2] if q.size() > 2 and q[0] == "Drive" else 0.0
	match q[0]:
		"Run": run_to(q[2])
		"Leap": leap_to(q[2], q[3])
		_: start(q[0])
func same(ahead: float) -> bool: var h := hitpoint(ahead); return Map.inside(h, 0.6) and absf(Map.hy(h) - Map.hy(Map.xz(bp))) < 0.05
func choose() -> void:
	hold = 1.0
	if clip == "IdleT":
		var k := bot.randf(); if k < 0.62: run_to(bot.randf_range(14, 52))
		elif k < 0.8 and same(9.3): start("Fire")
		elif Map.hy(Map.xz(bp)) in [0.0, Map.Y3] and absf(Map.hy(hitpoint(2.5)) - Map.hy(hitpoint(-2.5))) < 0.01: start("ToHuman")
	else:
		var at_spot := false; for s in SPOTS: if (s[0] as Vector2).distance_to(Map.xz(bp)) < 0.1 and absf(wrapf(s[1] - byaw, -PI, PI)) < 0.05: at_spot = true
		var k := bot.randf()
		if (at_spot or same(8.7)) and k < 0.6: start("Drive")
		elif k < 0.75: var s: Array = SPOTS[bot.randi() % 4]; leap_to(s[0], s[1])
		elif k < 0.9: var q: Vector2 = LOWS[bot.randi() % 4]; leap_to(q, atan2(P.x - q.x, P.z - q.y))
		else: start("ToTank")
func edge_clank() -> void: add("edge"); shake = 0.7; var e := bone("Pile") * Vector3(0, -4.7, -0.2); fx.spark(e, fwd() * 2.0 + Vector3.UP * 3.0, 14, 8.0); fx.dust(e, 1.2, 6)
func land_hit() -> void:
	add("boss_land"); shake = 1.0; for q in [-1.4, 1.4]: fx.dust(bp + fwd().cross(Vector3.UP) * q, 2.0, 12)
	fx.shards(bp + Vector3.UP * 0.1, 8, 0.16, 5.0); var d := P - bp
	if surf == "gnd" and act != "leap" and safe <= 0.0 and absf(d.y) < 1.0 and Vector2(d.x, d.z).length() < 4.2: hit(Vector3(d.x, 0, d.z), "Blowback")
func drive() -> void:
	add("drive"); shake = maxf(shake, 0.6); var e := map.on_bridge(Vector2(0, map.S1)); fx.shards(Vector3(e.x, 0.1, e.z), 8, 0.15, 5.0); fx.dust(Vector3(e.x, 0, e.z + 0.3), 1.5, 8); fx.spark(bone("Ram").origin, Vector3(0, 2, 4), 8, 6.0)
func out() -> void: var e := gash_.position; fx.shards(e + Vector3.UP * 0.1, 8, 0.15, 5.0); fx.dust(e, 1.6, 8)
## 鉄骨が床に刺さった: 下にいれば、叩く向き(ボスから見て外)へ吹っ飛ぶ
func slam() -> void:
	add("slam"); stuck = 0.0; map.bridge = bone("Pile"); map.laid = true; map.measure(top()); shake = 1.0; var e: Vector3 = map.foot; gash_.position = e; gash_.rotation.y = byaw; gash_.visible = true
	for x in [-0.8, 0.8]: fx.dust(e + fwd().cross(Vector3.UP) * x, 2.0, 12)
	if not test: fx.slam(e + fwd() * 0.35 + Vector3.UP * 0.03, 1.45)
	fx.shards(e + Vector3.UP * 0.1, 12, 0.19, 6.0); fx.dust(e + fwd() * 0.8, 2.4, 14)
	if surf == "gnd" and act != "leap" and safe <= 0.0 and absf(P.y - e.y) < 1.0:
		var c := Geometry2D.get_closest_point_to_segment(Map.xz(P), Map.xz(e), Map.xz(map.low)); var d := Map.xz(P) - c
		if d.length() < 1.05: hit(fwd() + Vector3(d.x, 0, d.y) * 0.35, "Blowback")
## 鉄骨が抜け始める: ここからは新しく乗れない。乗っているセラは、そのまま運ばれる
func drop() -> void: map.laid = false
# ================= セラ
func tick() -> void:
	T += DT; tick_n += 1; at += DT; safe = maxf(0, safe - DT); dip = maxf(0, dip - DT); shake = maxf(0, shake - DT * 1.6); way = Vector3.ZERO; slope = Vector2.ZERO
	brain(DT); input(); control(DT); check(); body(DT)
	if test: camera(DT); return
	glint.call("feed", P + Vector3.UP * 1.05, act == "fling", DT, cpos)
	fx.advance(DT); camera(DT); burst.call("advance", DT)
	if act == "strike" and trail_live:
		var seg: PackedVector3Array = rig.call("get_blade_world_segment"); if seg.size() == 2: trail.call("sample_swing", seg[0], seg[1], float(rig.call("get_clip_time")), DT)
	trail.call("advance", DT, false)
	var w := P; var b := Basis(Vector3(1, slope.x, 0), Vector3.UP, Vector3(0, slope.y, 1)); lean.transform = Transform3D(b, player.position - b * player.position); mark.position = Vector3(w.x, (0.03 if not act in ["leap", "fling"] else 0.03 + Map.hy(Map.xz(w)) - w.y), w.z); mark.visible = surf != "br"
func _physics_process(_d: float) -> void: if running: tick()
func control(dt: float) -> void:
	match act:
		"", "run":
			if hop(stick): return
			move(vel * dt); if stick != Vector3.ZERO: way = stick; act = "run"
			else: act = ""
			if flick != Vector3.ZERO: do_flick()
			elif tap: tap = false; do_tap()
		"step":
			if hop(D.u): return
			var n := 4.0 / 15.0 + 5.0 * DT; var a := clampf((at - dt) / n, 0, 1); var b := clampf(at / n, 0, 1); move(D.u * 4.0 * (pow(1.0 - a, 1.9) - pow(1.0 - b, 1.9))); if at >= n: quit_act()
		"ride":      # 杭の先に乗っている: 足は杭に付いたまま。引き戻しが一番速くなった所で、その速さのまま跳ぶ
			B = Vector2(Map.MID, seat); face = (bp - P) * Vector3(1, 0, 1); var go_ := ct - (GO_D if deckshot else GO_L); rig.call("set_landing_progress", CROUCH if map.laid or go_ < -0.20 else lerpf(CROUCH, DEEP, smoothstep(-0.20, -0.06, go_)))
			if map.laid:
				if flick != Vector3.ZERO: do_flick()
			elif clip != "Pull" or ct >= (GO_D if deckshot else GO_L): fling()
		"fling":
			var f := clampf(at / D.T, 0, 1); var t: float = D.T * f; P = D.a + D.w * t + D.e * f * f; P.y = D.a.y + D.vy * t - GRAV * 0.5 * t * t; slope = D.sl * maxf(0.0, 1.0 - f * 5.0); rig.call("set_jump_progress", 0.12 + 0.88 * f); if test and at > 0.10: near_beam()
			if f >= 1.0: P = D.b; last_y = P.y; act = "land"; at = 0.0; rig.call("start_landing"); fx.dust(P, 1.5, 12); fx.shards(P + Vector3.UP * 0.05, 5, 0.09, 3.0); shake = maxf(shake, 0.3); add("fling_land"); face = (bp - P) * Vector3(1, 0, 1)
		"leap":
			var f := clampf(at / D.k.sec, 0, 1); if D.to == "br": D.b = map.on_bridge(D.q)
			P = Map.on_arc(D.a, D.b, D.k.h, f); if D.to == "br": P.y = maxf(P.y, map.foot.y)
			rig.call("set_jump_progress", f)
			if f >= 1.0 and D.to == "br": surf = "br"; B = D.q; P = D.b; act = "ride"; at = 0.0; rig.call("start_landing"); rig.call("set_landing_progress", CROUCH); fx.dust(P, 0.6, 4); glint.call("burst", P, fwd(), 5); dip = 0.22 if map.laid else 0.0; shake = maxf(shake, 0.22); add("ride"); add("ride_deck" if deckshot else "ride_flat"); bell.playing = not test
			elif f >= 1.0: surf = D.to; P = D.b; last_y = P.y; act = "land"; at = 0.0; rig.call("start_landing"); fx.dust(P, 0.8, 5); face = Vector3.ZERO
		"land": rig.call("set_landing_progress", clampf(at / 0.14, 0, 1)); if at >= 0.14: quit_act()
		"dash": var n: float = D.n; move((D.b - D.a) * (dt / n)); if at >= n: act = "strike"; swing(0)
		"strike":
			var k: int = D.k; if at >= [0.17, 0.17, 0.35][k] and not D.done: D.done = true; add("hit"); if D.get("aim") != null: burst.call("start_burst", aim_at(), Vector3.RIGHT); fx.shards(aim_at(), 4, 0.16, 6.0); fx.spark(aim_at(), Vector3(0, 2, 4), 6, 6.0); shake = maxf(shake, 0.25)
			if at >= [0.31, 0.31, 0.64][k]:
				trail.call("finish_swing"); trail_live = false
				if D.more > 0 and k < 2: D.more -= 1; swing(k + 1)
				elif at >= [0.41, 0.41, 0.74][k]: quit_act()
		"hurt":
			var n: float = D.n; var c: String = D.c; var a := clampf((at - dt) / n, 0, 1); var b := clampf(at / n, 0, 1); var e := (Blow.travelled(c, b) - Blow.travelled(c, a)) if c != "" else (pow(1.0 - a, 2.0) - pow(1.0 - b, 2.0)); move(D.u * float(D.d) * e)
			if at >= n: rig.call("finish_damage", false); act = ""; safe = 0.8
	flick = Vector3.ZERO; tap = false
	if not act in ["leap", "fling"]: stay()
## 刺さっている杭の先へ向かって走るか回避すると、先へ飛び乗る。向かっていなければ何も起きない
const CROUCH := 0.62; const DEEP := 0.30; const GRAV := 34.0; const REACH := 1.30
func hop(u: Vector3) -> bool:
	if not map.laid or not clip in ["Drive", "Pull"] or surf != "gnd" or absf(P.y - map.foot.y) > 0.6 or u == Vector3.ZERO: return false
	var to := (map.on_bridge(Vector2(Map.MID, seat)) - P) * Vector3(1, 0, 1); if to.length() > REACH or to.normalized().dot(u.normalized()) < 0.72: return false
	quit_act(); act = "leap"; at = 0.0; var q := Vector2(Map.MID, seat); D = {"a": P, "b": map.on_bridge(q), "to": "br", "q": q, "k": {"sec": 0.20, "h": 0.35}}; face = (bp - P) * Vector3(1, 0, 1); rig.call("start_jump"); return true
## 杭から離れる: 速さは杭と同じ所から始め、上と横へ踏み切る。ボスの足元、すぐ斬れる所へ着く
func fling() -> void:
	var r := Vector3(cos(byaw), 0, -sin(byaw)); var q := Map.xz(bp + fwd() * 2.90 + r * 0.85); if not Map.ok(q) or map.depth(q) > 0.0: q = map.near(q, bp.y)
	var b := Vector3(q.x, Map.hy(q), q.y); var vy := tipv.y + (3.6 if deckshot else 2.2); var s2 := vy * vy + 2.0 * GRAV * (P.y - b.y); var n := (vy + sqrt(maxf(s2, 1.0))) / GRAV; var w := tipv * Vector3(1, 0, 1) + r * 5.0; var d := (b - P) * Vector3(1, 0, 1)
	var sl := slope; quit_act(); surf = "gnd"; act = "fling"; at = 0.0; D = {"a": P, "b": b, "T": n, "vy": vy, "w": w, "e": d - w * n, "sl": sl}; face = -((P - bp) * Vector3(1, 0, 1)); ghost = 0.16; rig.call("start_jump"); add("fling"); ghost = n * 0.55
	var e := map.on_bridge(Vector2(Map.MID, seat + 0.25)); glint.call("burst", e, -tipv); fx.dust(e + Vector3.UP * 0.05, 0.8, 5); shake = maxf(shake, 0.25)
	flight.append([snappedf(n, 0.01), snappedf(tipv.length(), 0.1), snappedf((2.0 * d / n - w).dot(-fwd()), 0.1), 9.0, deckshot])
## 跳んでいる間の、体と杭のすき間(検査)
func near_beam() -> void:
	for h in [0.35, 1.0, 1.6]: var l: Vector3 = map.bridge.affine_inverse() * (P + Vector3.UP * h); if l.y < 3.1 and l.y > -4.9 - slide * 0.0: var g := Vector2(maxf(0.0, absf(l.x) - 0.49), maxf(0.0, absf(l.z) - 0.30)).length() - 0.32; flight[-1][3] = minf(flight[-1][3], snappedf(g, 0.01)); if opt.has("fd"): print("DBG ", deckshot, " t ", snappedf(at, 0.02), " h ", h, " すき間 ", snappedf(g, 0.01), " 体 ", (boss.transform.affine_inverse() * P).snapped(Vector3.ONE * 0.01), " 杭から ", l.snapped(Vector3.ONE * 0.01))
func move(v: Vector3) -> void:
	if surf == "br": return
	var old := Map.xz(P); var q := map.step(old, Vector2(v.x, v.z)); P = Vector3(q.x, P.y, q.y)
func stay() -> void:
	if surf == "br":
		if map.laid: seat = map.S1 - 0.30; B.y = seat
		P = map.on_bridge(B); P.y = maxf(P.y, map.foot.y if map.laid else -INF); var n := map.bridge.basis.z; slope = Vector2(-n.x / n.y, -n.z / n.y); return
	var p := Map.xz(P); var b := map.depth(p)
	if b > 0.0:
		if bspd > 2.5 and safe <= 0.0 and act != "hurt" and absf(P.y - bp.y) < 1.5: add("rammed"); var d := P - bp; hit(Vector3(d.x, 0, d.z).normalized() + fwd() * 0.7, "Blowback")
		p = map.push(p); P = Vector3(p.x, P.y, p.y)
	var h := Map.hy(p); P.y = move_toward(P.y, h, 0.14); var e := 0.15; var g := Vector2(Map.hy(p + Vector2(e, 0)) - Map.hy(p - Vector2(e, 0)), Map.hy(p + Vector2(0, e)) - Map.hy(p - Vector2(0, e))) / (2.0 * e); if g.length() < 0.6: slope = g
func do_flick() -> void:
	var u := flick.normalized()
	if surf != "br":
		var f := map.edge_leap(Map.xz(P), Map.xz(u)); if not f.is_empty(): add("leap_down"); leap(f); return
	else:
		var s := (u - fwd() * u.dot(fwd())).normalized() if absf(u.dot(fwd())) < 0.8 else fwd() * signf(u.dot(fwd())); var dn := map.near(Map.xz(P) + Map.xz(s) * 2.0); add("leap_off"); leap({"to": "gnd", "land": Vector3(dn.x, Map.hy(dn), dn.y)}); return
	add("step"); act = "step"; at = 0.0; D = {"u": u}; var aim := Vector3(sin(bodyyaw), 0, cos(bodyyaw)); rig.call("start_omni_step", DIRS.local_run_direction(u, aim, aim)); rig.call("spawn_step_launch_flare", u, 0.05)
func leap(f: Dictionary, big := false) -> void:
	quit_act(); act = "leap"; at = 0.0; D = {"a": P, "b": f.land, "to": f.to, "k": Map.arc(P, f.land)}
	if big: D.k.sec = clampf(0.42 + 0.045 * P.distance_to(f.land), 0.5, 0.85); D.k.h = 1.7
	face = ((f.land - P) * Vector3(1, 0, 1)).normalized() if not big else ((P - f.land) * Vector3(1, 0, 1)).normalized(); ghost = 0.16; rig.call("start_jump"); rig.call("spawn_step_launch_flare", face, 0.05); safe = maxf(safe, D.k.sec + 0.2)
func aim_at() -> Vector3: return bone("Torso").origin + Vector3(0, 1.0, 0) + fwd() * 0.8
func do_tap() -> void:
	add("tap"); D = {"k": 0, "done": false, "more": 2, "aim": null}; var to := P
	if to.distance_to(P) > 0.5: act = "dash"; at = 0.0; D.a = P; D.b = to; D.n = maxf(P.distance_to(to) / 11.5, 0.07); rig.call("start_melee_approach")
	else: act = "strike"; swing(0)
func swing(k: int) -> void: at = 0.0; D.k = k; D.done = false; rig.call("start_strike", ["melee1", "Melee2", "Melee3"][k]); trail.call("begin_swing", [0.012, 0.012, 0.18][k]); trail_live = true
func hit(u: Vector3, c: String) -> void:
	if act in ["hurt", "leap", "fling"]: return
	if surf == "br":      # 杭の上で当たったら、振り落とされる。刺さっている間は横の床へ、引き戻しの途中なら下の床へ
		add("knocked_off"); var q := map.near(Map.xz(P) + Map.xz(u).normalized() * 1.2)
		if not map.laid: leap({"to": "gnd", "land": Vector3(q.x, Map.hy(q), q.y)}); return
		surf = "gnd"; P = Vector3(q.x, Map.hy(q), q.y); last_y = P.y; offs = Vector3.ZERO
	quit_act(); add("blow" if c != "" else "hurt"); act = "hurt"; at = 0.0; u.y = 0; D = {"u": u.normalized(), "c": c, "n": Blow.seconds(c) if c != "" else 0.36, "d": 3.4 if c == "Blowback" else 1.9 if c != "" else 0.75}
	if c == "": rig.call("start_damage")
	else: var src: Vector3 = player.global_basis.inverse() * -D.u; rig.get("blowback").set("view", 0.0); rig.call("start_blowback", c, atan2(-src.x, -src.z), D.d)
func quit_act() -> void:
	match act:
		"step": rig.call("finish_side_step", false)
		"leap", "land", "ride", "fling": rig.call("finish_jump", false, false)
		"dash", "strike": trail_live = false; trail.call("stop_swing"); rig.call("finish_attack", false, false, false)
		"hurt": rig.call("finish_damage", false)
	act = ""; face = Vector3.ZERO
func body(dt: float) -> void:
	var aim := aim_at() - P; aim.y = 0; if aim.length() < 0.8: aim = Vector3(sin(bodyyaw), 0, cos(bodyyaw))
	if act != "hurt": bodyyaw = lerp_angle(bodyyaw, atan2(aim.x, aim.z), 1.0 - exp(-9.0 * dt))
	if face != Vector3.ZERO: bodyyaw = lerp_angle(bodyyaw, atan2(face.x, face.z), 1.0 - exp(-26.0 * dt))
	aim = Vector3(sin(bodyyaw), 0, cos(bodyyaw)); ghost = maxf(0, ghost - dt)
	if act in ["", "run"]:
		var r := slope.x * way.x + slope.y * way.z; var v: Vector3 = rig.call("v107_move_velocity", way * RUN / sqrt(1.0 + r * r), RUN, dt, false); var pf: Vector3 = rig.call("v107_visual_forward", aim)
		rig.call("set_moving", v.length_squared() > 0.0025, false, DIRS.local_run_direction(v, pf, aim), false); rig.call("set_run_gait_speed", v.length()); vel = v
	else: vel = Vector3.ZERO
	world.position.y = -P.y; player.position = Vector3(P.x, 0, P.z); player.global_basis = Basis.looking_at(aim, Vector3.UP); rig.call("set_locomotion_head_target", aim_at() + Vector3(0, -P.y, 0), true)
	if test: return
	var g := act == "step" or ghost > 0.0; rig.call("update_motion_afterimages", dt, g, g); var pv := bone("Pelvis").origin; shade.position = Vector3(pv.x, maxf(bp.y if clip != "Leap" else Map.hy(Vector2(pv.x, pv.z)), 0.0) + 0.03, pv.z); shade.rotation = Vector3(bpit, byaw, 0); var lo := smoothstep(3.1, 1.5, pv.y); shade.material_override.set_shader_parameter("half_size", Vector2(1.6, 1.6).lerp(Vector2(2.7, 2.2), lo)); shade.material_override.set_shader_parameter("pad", Vector2(2.9, 2.9).lerp(Vector2(1.7, 2.0), lo))
# ================= 検査: 毎コマ、岸か橋脚か橋の上に足があるか
var feet := [0.0, 0.0, 0.0, 0]
func foot_check() -> void:      # 鉄骨の上で、接地している足の中心が、鉄骨の真ん中から横へ何mか
	if surf != "br" or act != "run" or offs.length() > 0.02: return
	for q in ["Foot_L", "Foot_R"]:
		var f: Node3D = rig.find_child(q, true, false); if f == null: continue
		var l: Vector3 = map.bridge.affine_inverse() * (world.global_transform.affine_inverse() * f.global_position)
		if test and opt.has("fd") and tick_n % 7 == 0: print("FD ", q, " ", l.snapped(Vector3.ONE * 0.01), " B ", B.snapped(Vector2.ONE * 0.01), " yaw ", snappedf(bodyyaw, 0.01), " way ", way.snapped(Vector3.ONE * 0.01))
		if l.z < 0.42: feet[0] = maxf(feet[0], absf(l.x)); feet[1] += absf(l.x); feet[3] += 1
		feet[2] = maxf(feet[2], absf(l.x))
func check() -> void:
	add("ticks"); add("on_" + surf); var p := Map.xz(P); var why := ""
	if act == "fling":
		if P.y < Map.hy(p) - 0.05: why = "fling_low"
	elif act == "leap":
		if P.y < -0.02: why = "leap_low"
	elif surf == "br":
		if act != "ride": why = "no_ride"
	else:
		if absf(P.y - Map.hy(p)) > 0.35: why = "float"
		elif last_y - P.y > 0.3: why = "fall"
		elif not Map.ok(p, 0.3): why = "edge"
		add("on_deck" if P.y > 2.9 else "on_low" if P.y < 0.1 else "on_ramp")
	if not Map.inside(p, 0.0): why = "outside"
	last_y = P.y
	if why != "": bad.append([snappedf(T, 0.02), why, surf, act, clip, snapped(P, Vector3.ONE * 0.01)]); add("BAD_" + why)
	if tick_n % 6 == 0 and T > 1.0: frame_check()
## 画面: 縦長の戦闘の画面に、セラとボスの体の真ん中が入るか。上の床や壁が、セラを隠さないか
func frame_check() -> void:
	var a := P + Vector3.UP * 1.1; var b := bone("Torso").origin if clip != "Leap" else bp + Vector3.UP * 3.5; var f := (caim - cpos).normalized(); var r := f.cross(Vector3.UP).normalized(); var u := r.cross(f); var k := 1.0 / tan(deg_to_rad(30.5)); var ins := []
	for q in [a, b]: var v: Vector3 = q - cpos; var z := v.dot(f); ins.append(z > 0.2 and absf(v.dot(u) / z * k) < 1.0 and absf(v.dot(r) / z * k) < 0.5625)
	if opt.has("fd") and not (ins[0] and ins[1] and not hidden(cpos, a)): var o := []; for q in [a, b]: var v: Vector3 = q - cpos; var z := v.dot(f); o.append([snappedf(v.dot(r) / z * k / 0.5625, 0.01), snappedf(v.dot(u) / z * k, 0.01)]); print("DBG ", snappedf(T, 0.1), " ", ins, hidden(cpos, a), " ", surf, act, " ", clip, " P ", P.snapped(Vector3.ONE * 0.1), " B ", bp.snapped(Vector3.ONE * 0.1), " ", o)
	stats[0] += 1; stats[1] += int(ins[0]); stats[2] += int(ins[1]); stats[3] += int(ins[0] and ins[1]); stats[4] += int(not hidden(cpos, a))
static func hidden(c: Vector3, a: Vector3) -> bool:
	for i in 40:
		var q := c.lerp(a, (i + 0.5) / 40.0); if Map.inside(Vector2(q.x, q.z), 0.0) and q.y < Map.hy(Vector2(q.x, q.z)) + (0.28 if absf(Map.hy(Vector2(q.x, q.z)) - Map.Y3) < 0.01 else 0.0): return true
	return false
# ================= 操作: 台本か、でたらめ
## 乗れるかの試し: ボスはセラの立つ所へ打ち込む。0=回避でよけて先へ走る人 1=歩いてよけて先へ走る人 2=よけた後、先を狙わずに動く人
func try_ride() -> void:
	var R := func(m: float, s: float) -> float: return bot.randfn(m, s)
	if trial.is_empty() or trial.get("end", INF) < T:
		if not trial.is_empty(): var key := "%s%d" % ["deck" if trial.deck else "flat", trial.k]; add(key + "_n"); if trial.has("on"): add(key + "_on"); if trial.on < 0.0: pass
		if not trial.is_empty() and trial.get("blown", false): add("blown")
		var dk := bot.randf() < 0.5; quit_act(); surf = "gnd"; safe = 0.0; byaw = 0.0; bp = Vector3(0, 3, -17.25) if dk else Vector3(0, 0, -3); queue = []; go = {}; slide = 0.0; map.laid = false; form = "H"; start("Drive"); ct = 0.75
		P = Vector3(-0.6 + bot.randf_range(-0.4, 0.4), 0, bp.z + (12.0 if dk else 8.3) + bot.randf_range(-0.5, 0.6)); last_y = 0.0; var sl := 1.90 if dk else 1.40
		trial = {"deck": dk, "k": int(opt.get("who", "0")), "side": signf(bot.randf() - 0.5), "ang": R.call(0.0, 0.25), "dodge": sl - clampf(R.call(0.34, 0.06), 0.24, 0.5), "walk": sl - clampf(R.call(0.52, 0.05), 0.4, 0.62), "react": clampf(R.call(0.24, 0.05), 0.12, 0.4), "w": 0.0}
	var u := Vector3(trial.side * cos(trial.ang), 0, sin(trial.ang)); var since := stuck if map.laid or clip == "Pull" else -1.0
	if act == "hurt": trial.blown = true
	if act == "ride" and not trial.has("on"): trial.on = T
	if act == "ride" and opt.get("hits", "0") == "1" and bot.randf() < DT * 1.2: safe = 0.0; var h := bot.randf() * TAU; hit(Vector3(sin(h), 0, cos(h)), ["", "Blowback"][bot.randi() % 2])
	if clip == "Pull" and ct > 1.6 and not trial.has("end"): trial.end = T + 0.1
	if since < 0.0:
		stick = Vector3.ZERO
		if trial.k == 1 and clip == "Drive" and ct >= trial.walk: stick = u
		if trial.k != 1 and ct >= trial.dodge and not trial.has("did") and clip == "Drive": trial.did = true; flick = u
	elif since >= trial.react:
		if trial.k < 2: do_beam([])
		else:
			trial.w -= DT
			if trial.w <= 0.0: trial.w = bot.randf_range(0.3, 0.9); var a := bot.randf() * TAU; var c := bot.randf(); var tb := (bp - P) * Vector3(1, 0, 1); stick = tb.normalized() if c < 0.4 else Vector3(sin(a), 0, cos(a)) if c < 0.75 else Vector3.ZERO; tap = c > 0.85
func input() -> void:
	if opt.plan == "ride": try_ride(); return
	if test:
		bot_t -= DT
		if bot_t <= 0.0:
			bot_t = bot.randf_range(0.1, 1.1); var a := bot.randf() * TAU; stick = Vector3(sin(a), 0, cos(a)) if bot.randf() < 0.85 else Vector3.ZERO
			if map.laid and bot.randf() < (0.85 if int(opt.seed) % 2 == 1 else 0.4):      # 鉄骨へ向かう人
				var to := map.on_bridge(Vector2(Map.MID, seat)) - P; to.y = 0; stick = to.normalized()
		way_t -= DT      # 目当ての場所へ向かう人: 坂を上る、上の床を歩く、広場へ戻る
		if way_t <= 0.0: way_t = bot.randf_range(6.0, 16.0); way_l = [[], [Vector2(-15.2, 16.0), Vector2(-15.2, 0.0), Vector2(-8, -13)], [Vector2(14.4, 5.0), Vector2(14.4, -12), Vector2(0, -13)], [Vector2(0, -11), Vector2(-15, -4)], [Vector2(6, 9), Vector2(-5, 3)]][bot.randi() % 5].duplicate()
		if not way_l.is_empty() and surf == "gnd" and not (map.laid and int(opt.seed) % 2 == 1 and P.y < 1.0): var d: Vector2 = way_l[0] - Map.xz(P); stick = Vector3(d.x, 0, d.y).normalized(); if d.length() < 1.0: way_l.pop_front()
		if bot.randf() < DT * 1.4: var a := bot.randf() * TAU; flick = Vector3(sin(a), 0, cos(a))
		if bot.randf() < DT * 0.5: tap = true
		if bot.randf() < DT * (2.5 if act == "ride" else 0.25) and safe <= 0.0: var a := bot.randf() * TAU; hit(Vector3(sin(a), 0, cos(a)), ["", "Blowback", "Falldown"][bot.randi() % 3])
		return
	stick = Vector3.ZERO
	for q in script_: if T >= q[0] and T < q[1]: call("do_" + q[2], q)
func do_to(q: Array) -> void: var d: Vector3 = Vector3(q[3].x, 0, q[3].y) - P; d.y = 0; stick = d.normalized() if d.length() > 0.15 else Vector3.ZERO
func do_dir(q: Array) -> void: stick = q[3]
func do_beam(_q: Array) -> void: if map.laid and surf == "gnd" and act != "leap": stick = ((map.on_bridge(Vector2(Map.MID, seat)) - P) * Vector3(1, 0, 1)).normalized()      # 杭の先へ向かう
func do_flk(q: Array) -> void: if T - DT < q[0]: flick = q[3]
func do_hitit(q: Array) -> void: if T - DT < q[0]: tap = true
func plan() -> void:
	match opt.plan:
		"loop": bp = Vector3(-15.2, 0, 13.6); byaw = PI; P = Vector3(3.5, 0, 6.5); build_ring(); run_to(33.0); queue = [["ToHuman", 0.35], ["Leap", 0.35, Vector2(0, -17.25), 0.0], ["Drive", 0.25, 6.0]]; script_ = [[0.4, 2.6, "to", Vector2(-1.5, 6.0)], [3.2, 4.4, "to", Vector2(0.8, 5.0)]]
		"climb": bp = Vector3(0, 3, -17.25); P = Vector3(2.4, 0, 1.2); queue = [["Drive", 0.35, 4.6]]; script_ = [[2.55, 6.0, "beam"], [6.05, 6.15, "hitit"], [7.0, 7.1, "flk", Vector3(1, 0, -0.1)], [7.9, 8.9, "dir", Vector3(0.75, 0, 0.6)]]
		"jump": bp = Vector3(0, 3, -17.25); P = Vector3(4.0, 0, 6.5); queue = [["Leap", 0.5, Vector2(0, -1), 0.35], ["Drive", 0.5, 0.7], ["Leap", 0.4, Vector2(5.5, -17.25), 0.0]]; script_ = [[1.5, 2.3, "to", Vector2(5.4, 9.0)], [2.75, 2.85, "flk", Vector3(1, 0, 0.1)], [3.6, 4.6, "to", Vector2(4.5, 9.5)]]
		"ride1": bp = Vector3(0, 3, -17.25); P = Vector3(-0.5, 0, -4.6); queue = [["Drive", 0.35]]; script_ = [[1.93, 1.98, "flk", Vector3(1, 0, 0.35)], [2.45, 3.4, "beam"], [4.45, 4.5, "hitit"]]
		"ride0": bp = Vector3(0, 3, -17.25); P = Vector3(-0.5, 0, -4.6); queue = [["Drive", 0.35]]; script_ = [[1.93, 1.98, "flk", Vector3(1, 0, 0.35)], [2.95, 3.9, "beam"]]
		"ride2": bp = Vector3(0, 0, -3); P = Vector3(-0.5, 0, 5.5); queue = [["Drive", 0.35]]; script_ = [[1.43, 1.48, "flk", Vector3(1, 0, 0.35)], [1.95, 2.9, "beam"], [4.1, 4.15, "hitit"]]
		"down": bp = Vector3(14.4, 0, 8.0); byaw = PI; form = "T"; start("IdleT"); P = Vector3(-3.5, 3, -11.0); queue = [["Run", 0.3, 30.0]]; script_ = [[0.3, 1.6, "to", Vector2(-1.0, -10.2)], [2.0, 2.1, "flk", Vector3(0, 0, 1)], [3.0, 4.2, "to", Vector2(-2.5, -1.0)]]
# ================= カメラ
func camera(dt: float) -> void:
	var me := P; var tg := aim_at(); var pos: Vector3; var aim: Vector3; var fov := 61.0; fx.eye = cpos
	if view == "side": var c := (bp + me) * 0.5; pos = Vector3(c.x + 19.0, maxf(bp.y, me.y) + 7.0, c.z + 11.0); aim = c + Vector3.UP * 2.6; fov = 46.0
	elif view == "wide": pos = Vector3(30, 23, 33); aim = Vector3(-0.8, 1.0, -2.5); fov = 44.0
	elif view == "near": pos = bp + Vector3(9.5, 4.8, 12.5); aim = bp + Vector3.UP * 3.6; fov = 44.0
	else:
		var d := tg - me; d.y = 0; if d.length() > 2.2: var w := atan2(d.x, d.z); cyaw = lerp_angle(cyaw, w, 1.0 if cut else 1.0 - exp(-(3.2 + 5.0 * clampf(absf(wrapf(w - cyaw, -PI, PI)) - 0.15, 0.0, 1.0)) * dt))
		var f := Vector3(sin(cyaw), 0, cos(cyaw)); var r := f.cross(Vector3.UP); pos = me - f * 7.8 + Vector3.UP * 3.6 + r * 0.9; aim = (me + f * 5.0 + Vector3.UP * 1.9).lerp(tg, 0.30)
	if view == "follow":      # 壁ぎわで床に隠れる時だけ、寄りながら上がって見下ろす
		for i in 13:
			if not hidden(pos, me + Vector3.UP * 0.9): break
			pos += Vector3.UP * 0.55 + (me + Vector3.UP * 1.1 - pos) * Vector3(1, 0, 1) * 0.07
		var to := me + Vector3.UP * 1.1 - pos; var fl := Vector2(to.x, to.z).length(); var ps := atan2(to.y, fl); var av := aim - pos; var pa := atan2(av.y, Vector2(av.x, av.z).length()); if pa > ps + 0.36: var g := (av * Vector3(1, 0, 1)).normalized(); aim = pos + (g * cos(ps + 0.36) + Vector3.UP * sin(ps + 0.36)) * av.length()      # セラが画面の下へ切れない向き
	cpos = cpos.lerp(pos, 1.0 if cut else 1.0 - exp(-6.0 * dt)); caim = caim.lerp(aim, 1.0 if cut else 1.0 - exp(-7.0 * dt)); cut = false
	var up := Vector3.UP * world.position.y; var j := Vector3(sin(T * 61.0), sin(T * 53.0 + 1.0), 0) * shake * shake * 0.28; cam.fov = fov; cam.v_offset = 2.0 * cpos.distance_to(me) * tan(deg_to_rad(fov) * 0.5) * fx.jolting(dt); cam.look_at_from_position(cpos + j + up, caim + j * 0.6 + up)
