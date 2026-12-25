extends SceneTree
## KITE の動作を kite_motion_bank.res へ書き出す(制作専用)。モデルか動作を作り直したら実行する。
## 動作の元は docs/modeling_reviews/kite_v2/KITE_motions.glb(モーションスタジオに登録したものと同じ動作)。
## godot --headless --path <プロジェクト> -s tools/kite/build_motion_bank.gd
## 既定のインポートは変化しないトラックを捨て、動作を切り替えると前の姿勢が残るため、全トラックを保存する。
const MODEL := "res://kite_gate/KITE.glb"
const SOURCE := "res://docs/modeling_reviews/kite_v2/KITE_motions.glb"
# ゲームで使わない動作(モーションスタジオには残る)
const SKIP := ["Claw", "Flight_Idle", "Flight_Bank", "Flight_Charge", "Transform", "浮遊待機"]
# 技の当たりを測る点: 節と、その節の中で一番外にある頂点の向き(0なら節の付け根)
const POINTS := {"body":["Shell",Vector3.ZERO],"nose":["Nose",Vector3(0,0,1)],"wing_l":["Wing_L",Vector3(1,0,0)],"wing_r":["Wing_R",Vector3(-1,0,0)],
	"foot_l":["ToeC_L",Vector3(0,-1,1)],"foot_r":["ToeC_R",Vector3(0,-1,1)],"knee_l":["Shin_L",Vector3.ZERO],"knee_r":["Shin_R",Vector3.ZERO],
	"hand_l":["Finger2B_L",Vector3.ZERO],"hand_r":["Finger2B_R",Vector3.ZERO],"palm_r":["Hand_R",Vector3.ZERO],"elbow_l":["Forearm_L",Vector3.ZERO]}
const BANK := "res://kite_gate/kite_motion_bank.res"
const HZ := 60.0
const TIPS := {"Nose":Vector3(0,0,1),"Wing_L":Vector3(1,0,0),"Wing_R":Vector3(-1,0,0),"Hand_L":Vector3(0,-1,0),"Hand_R":Vector3(0,-1,0),
	"ToeC_L":Vector3(0,-1,1),"ToeC_R":Vector3(0,-1,1),"Heel_L":Vector3(0,-1,-1),"Heel_R":Vector3(0,-1,-1),"Hood":Vector3(0,1,0),"Flap_L":Vector3(0,0,-1),"Flap_R":Vector3(0,0,-1)}

func _initialize() -> void:
	_run.call_deferred()

func _verts(m: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in m.mesh.get_surface_count():
		out.append_array(m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	return out

func _far(part: Node3D, way: Vector3, markers: Dictionary) -> Vector3:
	if way == Vector3.ZERO:
		return Vector3.ZERO
	return markers[String(part.name)]

func _run() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file(ProjectSettings.globalize_path(SOURCE), state) == OK)
	var model := doc.generate_scene(state, 30, false, false) as Node3D
	root.add_child(model)
	await process_frame
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var clouds := {}
	for m: MeshInstance3D in meshes:
		clouds[m] = _verts(m)
	# 変形で部品を拡縮しない決まり。倍率のトラックが一つでもあれば止める
	for source in player.get_animation_list():
		var anim := player.get_animation(source)
		for i in anim.get_track_count():
			assert(anim.track_get_type(i) != Animation.TYPE_SCALE_3D, "scale track: %s %s" % [source, anim.track_get_path(i)])
	# 飛行姿勢で外側に来る頂点を、カメラの収まりと軌跡の目印にする
	player.play(&"Transform")
	player.seek(2.0, true)
	var markers := {}
	for name: String in TIPS:
		var m := model.find_child(name, true, false) as MeshInstance3D
		var best := -INF
		for v in clouds[m]:
			var d: float = (m.global_transform * v).dot(TIPS[name])
			if d > best:
				best = d
				markers[name] = v
	# 変形の途中で攻撃を止められた時に、どこから人型へ戻せばよいかを探すための見本
	# (部品は伸び縮みしない。変形でだけ滑る節の位置を比べるので、手足の振りには左右されない)
	var folding := ["Waist_A", "Waist_B", "Shoulder_L", "Drum_L", "Hood", "Nose", "WingLight_L"]
	var spots := func() -> Array:
		return folding.map(func(n): return (model.find_child(n, true, false) as Node3D).position)
	var gap := func(a: Array, b: Array) -> float:
		var d := 0.0
		for q in a.size():
			d += (a[q] as Vector3).distance_to(b[q])
		return d
	var unfold: Array = []
	player.play(&"Transform_Back")
	for i in 121:
		player.seek(minf(i / HZ, 1.9999), true)
		unfold.append(spots.call())
	var bank := AnimationLibrary.new()
	var clips := {}
	for source in player.get_animation_list():
		var name := String(source).trim_suffix("-loop")
		if SKIP.has(name):
			continue
		var anim := player.get_animation(source).duplicate(true) as Animation
		anim.loop_mode = Animation.LOOP_LINEAR if String(source).ends_with("-loop") else Animation.LOOP_NONE
		bank.add_animation(name, anim)
		player.play(source)
		var info := {"length": anim.length}
		var move := name.unicode_at(0) > 127
		var rows := {}
		for key: String in POINTS:
			rows[key] = []
		var fold := []
		for i in (roundi(anim.length * HZ) + 1 if move else 0):
			player.seek(minf(i / HZ, anim.length - 0.0001), true)
			for key: String in POINTS:
				var part := model.find_child(POINTS[key][0], true, false) as Node3D
				rows[key].append(part.global_transform * _far(part, POINTS[key][1], markers))
			# 待機(人型)なら 2.0、飛行形態なら 0.0 になる
			var now: Array = spots.call()
			var best := INF
			var at := 2.0
			if gap.call(now, unfold[-1]) > 0.002:
				for k in unfold.size():
					var d: float = gap.call(now, unfold[k])
					if d < best:
						best = d
						at = k / HZ
			fold.append(at)
		if move:
			for key: String in POINTS:
				info[key] = PackedVector3Array(rows[key])
			info["fold"] = PackedFloat32Array(fold)
		clips[name] = info
		print(name, " tracks ", anim.get_track_count(), " length ", anim.length, " fold ", fold.min())
	bank.set_meta("clips", clips)
	bank.set_meta("markers", markers)
	bank.set_meta("glb_sha", FileAccess.get_sha256(MODEL))
	print("saved ", ResourceSaver.save(bank, BANK, ResourceSaver.FLAG_COMPRESS), " markers ", markers)
	quit()
