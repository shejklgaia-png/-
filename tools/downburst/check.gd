extends SceneTree
func _initialize() -> void:
	for f: String in ["tuning", "actor", "ground", "air", "look", "moves", "parts", "battle"]:
		var s := load("res://downburst_gate/downburst_%s.gd" % f) as Script
		print(f, " ", s != null and s.can_instantiate())
	quit()
