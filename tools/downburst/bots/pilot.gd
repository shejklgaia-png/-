extends "res://tools/renso/bots/pilot.gd"
## 指は共通の仮想プレイヤーと同じ。避ける向きの名前だけ、先にこのボスの見方(downburst_view.gd)へ聞く。
func way_of(name: String, out: Vector3) -> Vector3:
	if name in ["with", "eye"]:
		var to: Vector3 = view.way(name)
		return to if to.length() > 0.02 else out * 0.01
	return super.way_of(name, out)


## 嵐の真ん中へ走る時だけは、着いたら止まる(行き過ぎない)
func run(way: Vector3) -> void:
	if now < _run_until and str(_plan.get("way", "")) == "eye" and _plan.get("done", false):
		view.threat()
		var to: Vector3 = view.way("eye")
		if to.length() < 0.02:
			still()
			return
		way = to
	super.run(way)
