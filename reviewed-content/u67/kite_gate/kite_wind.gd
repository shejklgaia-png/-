extends Node3D
## Original KITE R09 #12 scrap-strip geometry. The KITE controller owns the only clock.
## Call prepare_arena on entering the stage; never attach a moving boss as our parent.
const STRIPS = preload("res://kite_gate/wind_strips.tscn")
const BEATS := [109., 129., 149.]
const WIDTH := 10.5 # frames @ 60 Hz, matches viewer .175 s
const DELAYS := [0., 1.8, 3.72, 4.44, 2.28, 3.96]
const LIFT := [.105, .115, .095, .105, .09, .11] # first beat, metres
const TRAVEL := [.09, .10, .085, .095, .075, .085] # first beat, metres
const LAST_LANDING := 163.94 # 149 + 4.44 + 10.5
var _pieces: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _launch: Array[Transform3D] = []
var _opposite := Vector3.ZERO
var _last_frame := -1.
var _running := false

func prepare_arena(origin_world: Vector3) -> void:
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, origin_world)
	if _pieces.is_empty():
		var pool := STRIPS.instantiate()
		add_child(pool)
		for p: Node3D in pool.get_children():
			_pieces.append(p)
			_rest.append(p.transform)
			_launch.append(p.transform)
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
	_running = false
	_last_frame = -1.
	for i in _pieces.size():
		_pieces[i].transform = _rest[i]
		_launch[i] = _rest[i]

func begin_rush(travel_world: Vector3) -> void:
	# Invalid/vertical movement cannot invent a horizontal direction.
	end_rush()
	if not travel_world.is_finite() or _pieces.is_empty():
		return
	var heading := Vector3(travel_world.x, 0., travel_world.z)
	if heading.length_squared() < 0.000001:
		return
	_opposite = -heading.normalized()
	for i in _pieces.size():
		_launch[i] = _pieces[i].transform
	_last_frame = -1.
	_running = true

func sample_frame(frame_60: float) -> void:
	if not _running or not is_finite(frame_60) or frame_60 <= _last_frame or frame_60 <= BEATS[0]:
		return
	_last_frame = frame_60
	for i in _pieces.size():
		var height := 0.
		var slip := 0.
		var pitch := 0.
		for j in BEATS.size():
			var u := clampf((frame_60 - BEATS[j] - DELAYS[i]) / WIDTH, 0., 1.)
			var gain := 1. + .11 * j
			# Delayed onset / early completion: not even the landing frame carries lateral motion.
			slip += float(TRAVEL[i]) * gain * smoothstep(.12, .88, u)
			if u > 0. and u < 1.:
				var arc := sin(PI * u)
				height = float(LIFT[i]) * gain * arc
				pitch = .135 * gain * arc * sin(PI * (u + .10))
		var pose := _launch[i]
		pose.origin += Vector3.UP * height + _opposite * slip
		if not is_zero_approx(pitch):
			pose.basis = Basis(_opposite.cross(Vector3.UP), pitch) * pose.basis
		if _pieces[i].transform != pose:
			_pieces[i].transform = pose
	if frame_60 >= LAST_LANDING:
		_running = false

func end_rush() -> void:
	# Cancellation may occur between beats. No horizontal snap, even if interrupted midair.
	if not _running:
		return
	for i in _pieces.size():
		var p := _pieces[i].position
		var pose := _launch[i]
		pose.origin.x = p.x
		pose.origin.z = p.z
		_pieces[i].transform = pose
	_running = false

func is_rush_active() -> bool:
	return _running


# The close-pass cue shares the six meshes, not its phase with the #12 warning.
# Input is the real animated chest in global metres (not a guessed player offset).
const FLYBY_RADIUS := 5.4
const FLYBY_FULL_POWER_DISTANCE := 1.25
const FLYBY_MIN_HORIZONTAL_SPEED := 0.8
const FLYBY_IDS := [5, 6, 7, 8, 12]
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
var _flight_id := 0
var _flight_has_previous := false
var _flight_previous := Vector3.ZERO

func begin_flight(move_id: int) -> void:
	end_flight()
	if move_id not in FLYBY_IDS or _pieces.is_empty():
		return
	_flight_id = move_id
	_air_state.fill(0)
	_air_distance.fill(FLYBY_RADIUS * FLYBY_RADIUS)

func set_flight_sample(kite_world: Vector3, delta: float, is_flying: bool) -> void:
	if _flight_id == 0 or not is_finite(delta) or delta <= 0.:
		return
	# #12's original, grounded anticipatory beats always take precedence.
	# Forget the previous location here: never sweep the offscreen climb/turn.
	if _running:
		_flight_has_previous = false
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
	_flight_id = 0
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
	# Previous #12 direction restriction stays exact even with off-axis pieces.
	var fan := Vector3.ZERO if _flight_id == 12 else _air_offsets[i] * .19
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

