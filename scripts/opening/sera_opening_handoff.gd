extends RefCounted
## One-way boundary between a cinematic and the current game combat host.
## The same live scene owns the actors; this only transfers the final pose.
## Debug seeking is deliberately not an entry source.

enum Phase { EMPTY, READY, ENTERING, IN_BATTLE }
enum Source { NATURAL_END, PLAYER_SKIP, DEBUG_SEEK }

const ACTORS := [&"sera", &"crate", &"salvage", &"camera"]

var _phase := Phase.EMPTY
var _checkpoint: Dictionary = {}
var last_error: String = ""

func arm(final_frame: Dictionary) -> bool:
	if _phase == Phase.ENTERING or _phase == Phase.IN_BATTLE:
		return _fail("Battle already owns the stage.")
	_phase = Phase.EMPTY
	_checkpoint.clear()
	for actor: StringName in ACTORS:
		var pose: Variant = final_frame.get(actor)
		if not pose is Transform3D:
			return _fail("Missing transform: %s" % actor)
		var t: Transform3D = pose
		if not t.is_finite() or absf(t.basis.determinant()) < 0.00001:
			return _fail("Invalid transform: %s" % actor)
	var fov: Variant = final_frame.get(&"camera_fov")
	if not (fov is int or fov is float) or not is_finite(float(fov)) or float(fov) <= 1.0 or float(fov) >= 179.0:
		return _fail("Invalid camera field of view.")
	var blade: Variant = final_frame.get(&"blade_id")
	if not (blade is String or blade is StringName) or String(blade).strip_edges().is_empty():
		return _fail("Missing the equipped opening blade.")
	_checkpoint = final_frame.duplicate(true)
	_phase = Phase.READY
	last_error = ""
	return true

func enter(source: Source, start_combat: Callable) -> bool:
	if source == Source.DEBUG_SEEK:
		return _fail("A debug seek cannot start live combat.")
	if source != Source.NATURAL_END and source != Source.PLAYER_SKIP:
		return _fail("Unknown cinematic completion source.")
	if _phase != Phase.READY:
		return _fail("No armed cinematic handoff, or combat has already started.")
	if not start_combat.is_valid():
		return _fail("Combat callback not available.")
	_phase = Phase.ENTERING
	var accepted: Variant = start_combat.call(_checkpoint.duplicate(true))
	if accepted != true:
		_phase = Phase.READY
		return _fail("Combat did not take ownership of the stage.")
	_phase = Phase.IN_BATTLE
	last_error = ""
	return true

func battle_checkpoint() -> Dictionary:
	if _phase != Phase.IN_BATTLE:
		return {}
	return _checkpoint.duplicate(true)

func _fail(reason: String) -> bool:
	last_error = reason
	return false
