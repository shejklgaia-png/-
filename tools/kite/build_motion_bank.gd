extends SceneTree
## KITE.glb の動作を kite_motion_bank.res へ書き出す(制作専用)。モデルを作り直したら実行する。
## godot --headless --path <プロジェクト> -s tools/kite/build_motion_bank.gd
## 既定のインポートは変化しないトラックを捨て、動作を切り替えると前の姿勢が残るため、全トラックを保存する。
const MODEL := "res://kite_gate/KITE.glb"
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

func _run() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file(ProjectSettings.globalize_path(MODEL), state) == OK)
	var model := doc.generate_scene(state, 30, false, false) as Node3D
	root.add_child(model)
	await process_frame
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var clouds := {}
	for m: MeshInstance3D in meshes:
		clouds[m] = _verts(m)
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
	var bank := AnimationLibrary.new()
	var clips := {}
	for source in player.get_animation_list():
		var anim := player.get_animation(source).duplicate(true) as Animation
		var name := String(source).trim_suffix("-loop")
		anim.loop_mode = Animation.LOOP_LINEAR if String(source).ends_with("-loop") else Animation.LOOP_NONE
		bank.add_animation(name, anim)
		player.play(source)
		var body := PackedVector3Array()
		var claw := PackedVector3Array()
		var low := PackedFloat32Array()
		var hand := model.find_child("Finger2B_L", true, false) as Node3D
		var shell := model.find_child("Shell", true, false) as Node3D
		for i in roundi(anim.length * HZ) + 1:
			player.seek(minf(i / HZ, anim.length - 0.0001), true)
			body.append(shell.global_position)
			claw.append(hand.global_position)
			var y := INF
			for m: MeshInstance3D in clouds:
				if m.global_position.y > 4.6:
					continue
				var t := m.global_transform
				for v in clouds[m]:
					y = minf(y, t.origin.y + t.basis.x.y * v.x + t.basis.y.y * v.y + t.basis.z.y * v.z)
			low.append(y)
		clips[name] = {"length": anim.length, "body": body, "low": low}
		if name == "Claw":
			clips[name]["claw"] = claw
		print(name, " tracks ", anim.get_track_count(), " length ", anim.length, " low ", low[0], " min ", Array(low).min())
	bank.set_meta("clips", clips)
	bank.set_meta("markers", markers)
	bank.set_meta("glb_sha", FileAccess.get_sha256(MODEL))
	print("saved ", ResourceSaver.save(bank, BANK, ResourceSaver.FLAG_COMPRESS), " markers ", markers)
	quit()
