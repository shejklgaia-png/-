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
	_clear_grab_dust()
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
const FLYBY_IDS := [5, 6, 7, 8, 12, 14]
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


# Cosmetic ground cloud for move 14's confirmed landing. One existing arena
# owner, one mesh, no new timers, particles, collisions, or scene callbacks.
const GRAB_DUST_LIFE := .46
const DUST_SILHOUETTE := [Vector2(1.,.05),Vector2(.68,.72),Vector2(.17,.94),
	Vector2(-.40,.80),Vector2(-.91,.53),Vector2(-1.04,.02),Vector2(-.64,-.52),
	Vector2(.55,-.53)]
var _grab_dust: MeshInstance3D
var _grab_dust_mesh: ImmediateMesh
var _grab_dust_mat: StandardMaterial3D
var _dust_age := GRAB_DUST_LIFE
var _dust_turn := 0.0

func begin_grab_dust(contact_world: Vector3, direction: Vector3) -> void:
	if not contact_world.is_finite():
		return
	if _grab_dust == null:
		_grab_dust_mesh = ImmediateMesh.new()
		_grab_dust_mat = StandardMaterial3D.new()
		_grab_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_grab_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grab_dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_grab_dust_mat.vertex_color_use_as_albedo = true
		_grab_dust_mat.vertex_color_is_srgb = true
		_grab_dust = MeshInstance3D.new()
		_grab_dust.name = "GrabGroundDust"
		_grab_dust.mesh = _grab_dust_mesh
		_grab_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_grab_dust.hide()
		add_child(_grab_dust)
	_grab_dust.global_position = Vector3(contact_world.x,global_position.y+.012,contact_world.z)
	_dust_turn = atan2(direction.x,direction.z)
	_dust_age = 0.0

func advance_grab_dust(delta: float) -> void:
	if _dust_age >= GRAB_DUST_LIFE or delta <= 0.0:
		return
	_dust_age = minf(_dust_age + delta,GRAB_DUST_LIFE)
	_grab_dust_mesh.clear_surfaces()
	if _dust_age >= GRAB_DUST_LIFE:
		_grab_dust.hide()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var x_axis := cam.global_basis.x
	x_axis.y = 0.0
	x_axis = x_axis.normalized() if x_axis.length_squared()>.0001 else Vector3.RIGHT
	var u := _dust_age / GRAB_DUST_LIFE
	_grab_dust_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_grab_dust_mat)
	for i in 10:
		var angle := _dust_turn + TAU * float(i)/10. + cos(float(i)*4.51)*.16
		var axis := Vector3(sin(angle),0.,cos(angle))
		var i_gain := .8 + .25*cos(float(i)*2.2)
		var distance := (.22 + 1.72*(1.-pow(1.-u,2.7))) * i_gain
		var extent := (.30 + .26 * u) * i_gain
		var opacity := (.59 + .18*i_gain) * smoothstep(0.,.09,u) * (1.-smoothstep(.25,.98,u))
		var p := axis * distance + Vector3.UP * (.06 + (.17+.21*i_gain)*sin(PI*u*.88))
		var tint := Color(.71+.055*i_gain,.64+.048*i_gain,.53+.042*i_gain,opacity)
		_emit_grab_puff(p,x_axis,extent,(.18+.14*u)*i_gain,tint)
	# Short grit streaks just above the floor; opacity drops before the cloud.
	if u < .41:
		for i in 8:
			var a := _dust_turn + float(i)*2.39
			var axis := Vector3(sin(a),0.,cos(a))
			var s := .78+.22*cos(float(i)*3.2)
			var q := axis * (.33+2.8*u*s) + Vector3.UP*(.023+.14*sin(u / .41 * PI)*s)
			_dust_vertex(q,Color(.74,.58,.41,.88*(1.-u/.41)))
			_dust_vertex(q-axis*.19+x_axis*.027,Color(.60,.43,.31,0.))
			_dust_vertex(q-x_axis*.031,Color(.66,.49,.35,.72*(1.-u/.41)))
	_grab_dust_mesh.surface_end()
	_grab_dust.show()

func _emit_grab_puff(p: Vector3, side: Vector3, width: float, height: float, tint: Color) -> void:
	var rim := Color(tint.r,tint.g,tint.b,0.03*tint.a)
	var soft := Color(tint.r,tint.g,tint.b,.78*tint.a)
	for j in DUST_SILHOUETTE.size():
		var va: Vector2 = DUST_SILHOUETTE[j]
		var vb: Vector2 = DUST_SILHOUETTE[(j+1)%DUST_SILHOUETTE.size()]
		var da := side*(va.x*width)+Vector3.UP*(va.y*height)
		var db := side*(vb.x*width)+Vector3.UP*(vb.y*height)
		var a := p+da
		var b := p+db
		a.y = maxf(.01,a.y)
		b.y = maxf(.01,b.y)
		var ma := p.lerp(a,.68)
		var mb := p.lerp(b,.68)
		_dust_vertex(p,tint)
		_dust_vertex(ma,soft)
		_dust_vertex(mb,soft)
		_dust_vertex(ma,soft)
		_dust_vertex(a,rim)
		_dust_vertex(b,rim)
		_dust_vertex(ma,soft)
		_dust_vertex(b,rim)
		_dust_vertex(mb,soft)

func _dust_vertex(p: Vector3, tint: Color) -> void:
	_grab_dust_mesh.surface_set_color(tint)
	_grab_dust_mesh.surface_add_vertex(p)

func _clear_grab_dust() -> void:
	_dust_age = GRAB_DUST_LIFE
	if _grab_dust != null:
		_grab_dust_mesh.clear_surfaces()
		_grab_dust.hide()
