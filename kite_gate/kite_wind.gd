extends Node3D
## Scrap strips stirred by close passes. The KITE controller owns the only clock.
## Call prepare_arena on entering the stage; never attach a moving boss as our parent.
const STRIPS = preload("res://kite_gate/wind_strips.tscn")
var _pieces: Array[Node3D] = []
var _rest: Array[Transform3D] = []

func prepare_arena(origin_world: Vector3) -> void:
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, origin_world)
	if _pieces.is_empty():
		var pool := STRIPS.instantiate()
		add_child(pool)
		for p: Node3D in pool.get_children():
			_pieces.append(p)
			_rest.append(p.transform)
			_air_state.append(0)
			_air_distance.append(0.)
			_air_base.append(p.transform)
			_air_axes.append(Vector3.ZERO)
			_air_offsets.append(Vector3.ZERO)
			_air_time.append(0.)
			_air_power.append(0.)
	reset_arena()

func reset_arena() -> void:
	end_flight()
	for i in _pieces.size():
		_pieces[i].transform = _rest[i]

# Input is the real animated chest in global metres (not a guessed player offset).
const FLYBY_RADIUS := 5.4
const FLYBY_FULL_POWER_DISTANCE := 1.25
const FLYBY_MIN_HORIZONTAL_SPEED := 0.8
const FLYBY_LIFT_GAIN := [.98, 1.11, .93, 1.03, .87, 1.07]
const FLYBY_SLIDE_GAIN := [1.02, .95, 1.1, 1.04, .92, .97]
var _air_state := PackedByteArray() # 0 unspent, 1 rising/sliding, 2 settled this pass
var _air_distance := PackedFloat32Array()
var _air_base: Array[Transform3D] = []
var _air_axes: Array[Vector3] = []
var _air_offsets: Array[Vector3] = []
var _air_time := PackedFloat32Array()
var _air_power := PackedFloat32Array()
var _air_count := 0
var _flying := false
var _flight_has_previous := false
var _flight_previous := Vector3.ZERO

## 錐揉みの前に、床の大きい板もその場で鳴る
var _calm: Array[Transform3D] = []
var _shiver := -1.0
var _shiver_for := 1.0

func shiver(seconds: float) -> void:
	end_flight()
	_calm.clear()
	for p in _pieces:
		_calm.append(p.transform)
	_shiver = 0.0
	_shiver_for = seconds

func tremble(delta: float) -> void:
	if _shiver < 0.0:
		return
	_shiver += delta
	var u := _shiver / _shiver_for
	var amount := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.92, 1.0, u))
	for i in _pieces.size():
		var beat := _shiver * (46.0 + 9.0 * i) + i * 2.0
		var pose := _calm[i]
		pose.basis = Basis(Vector3.RIGHT.rotated(Vector3.UP, i * 1.9), 0.20 * amount * sin(beat)) * pose.basis
		pose.origin.y += 0.17 * amount * absf(sin(beat))
		_pieces[i].transform = pose
	if u >= 1.0:
		_shiver = -1.0

func begin_flight() -> void:
	end_flight()
	if _pieces.is_empty():
		return
	_flying = true
	_air_state.fill(0)
	_air_distance.fill(FLYBY_RADIUS * FLYBY_RADIUS)

func set_flight_sample(kite_world: Vector3, delta: float, is_flying: bool) -> void:
	if not _flying or not is_finite(delta) or delta <= 0.:
		return
	if _air_count > 0:
		_advance_flyby(delta)
	if not is_flying or not kite_world.is_finite():
		if _flight_has_previous:
			# Authored flight may end exactly at closest approach; retain its cue.
			for i in _pieces.size():
				if _air_state[i] == 0:
					_kick_from_flyby(i)
		_flight_has_previous = false
		return
	if _flight_has_previous:
		_scan_flyby(_flight_previous, kite_world, delta)
	_flight_previous = kite_world
	_flight_has_previous = true

func is_flight_scattering() -> bool:
	return _air_count > 0

func end_flight() -> void:
	if _air_count > 0:
		for i in _pieces.size():
			if _air_state[i] != 1:
				continue
			# If interrupted, don't drag the strip further along the ground.
			var p := _pieces[i].position
			var pose := _air_base[i]
			pose.origin.x = p.x
			pose.origin.z = p.z
			_pieces[i].transform = pose
			_air_state[i] = 2
	_air_count = 0
	_flying = false
	_flight_has_previous = false

func _scan_flyby(from: Vector3, to: Vector3, delta: float) -> void:
	var path := to - from
	var flat := Vector3(path.x, 0., path.z)
	if flat.length_squared() < pow(FLYBY_MIN_HORIZONTAL_SPEED * delta, 2):
		return
	var left := Vector3.UP.cross(flat.normalized())
	var backward := -flat.normalized()
	var path_len_sq := path.length_squared()
	for i in _pieces.size():
		if _air_state[i] != 0:
			continue
		var p := _pieces[i].global_position
		var t := clampf(path.dot(p - from) / path_len_sq, 0., 1.)
		var at := from + path * t
		var d_sq := p.distance_squared_to(at)
		if d_sq < _air_distance[i]:
			_air_distance[i] = d_sq
			_air_axes[i] = backward
			var side := (p - at).dot(left)
			_air_offsets[i] = left * clampf(side / 2.5, -1., 1.)
		# Closest point on the interior or trailing side of the segment means
		# the pass has arrived. Accumulate while it approaches so effect
		# strength reflects the actual closest pass, not the search boundary.
		if t < .9999:
			_kick_from_flyby(i)

func _kick_from_flyby(i: int) -> void:
	if _air_distance[i] >= FLYBY_RADIUS * FLYBY_RADIUS - .00001:
		return
	var strength := 1. - smoothstep(FLYBY_FULL_POWER_DISTANCE, FLYBY_RADIUS, sqrt(_air_distance[i]))
	if strength < .006:
		return
	_air_state[i] = 1
	_air_count += 1
	_air_time[i] = 0.
	_air_power[i] = strength
	_air_base[i] = _pieces[i].transform
	var fan := _air_offsets[i] * .19
	_air_offsets[i] = (_air_axes[i] + fan).normalized() * (.62 * FLYBY_SLIDE_GAIN[i] * strength)

func _advance_flyby(delta: float) -> void:
	for i in _pieces.size():
		if _air_state[i] != 1:
			continue
		_air_time[i] += delta
		var s := _air_power[i]
		var u := clampf(_air_time[i] / (.27 + s * .17), 0., 1.)
		var pose := _air_base[i]
		pose.origin += _air_offsets[i] * smoothstep(.10, .86, u)
		if u < 1.:
			# Heavier plate: one quick rise and shallow tilt, no full spin or bounce.
			var lift := sin(PI * pow(u, .79))
			pose.origin.y += .29 * FLYBY_LIFT_GAIN[i] * s * lift
			var pitch := .29 * s * lift * cos(PI * .76 * u)
			pose.basis = Basis(_air_axes[i].cross(Vector3.UP), pitch) * pose.basis
		else:
			_air_state[i] = 2
			_air_count -= 1
		_pieces[i].transform = pose

