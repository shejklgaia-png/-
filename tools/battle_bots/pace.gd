extends SceneTree
## 1コマの計算(台本、動き、当たり)にかかる時間を測る。描く時間は含まない。ほかの計算が動いていない時だけ信じる。
## godot --headless --fixed-fps 60 --path . -s res://tools/battle_bots/pace.gd -- 場面 台帳view 秒 [ハイ版なら hi]
const Pilot := preload("res://tools/battle_bots/pilot.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args(); var w: Node
	seed(1)
	if a.size() > 3 and a[3] == "hi": load("res://kite_gate/kite_look.gd").set("fine", true)
	change_scene_to_file(a[0])
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	if w._moves.get("_rng") != null: w._moves._rng.seed = 8
	w.player_hp = 1e6; w.target_hp = 100000000
	var view: RefCounted = load(a[1]).new(); view.setup(w)
	var pilot := Pilot.new(); pilot.setup(w, view, "middle", "free", 1)
	var ms: Array = []; var last := Time.get_ticks_usec()
	for i in int(float(a[2]) * 60.0):
		await process_frame
		var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
		if not w._finished: pilot.tick(1.0 / 60.0)
	ms.sort()
	print("PACE ", a, " 中央 ", snappedf(ms[ms.size() / 2], 0.01), " 上位5% ", snappedf(ms[int(ms.size() * 0.95)], 0.01), " 上位1% ", snappedf(ms[int(ms.size() * 0.99)], 0.01), " 最大 ", snappedf(ms[-1], 0.01))
	quit()
