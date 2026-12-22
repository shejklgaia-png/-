extends "res://scripts/main.gd"
## KITE owns its rig, its attack clock and its destructible wing sockets.
## The shared combat controller owns all SERA inputs, weapons, guard and EN.
const KiteActor = preload("res://kite_gate/kite_actor.gd")
const KiteTrails = preload("res://kite_gate/kite_motion_trails.gd")
const KiteParts = preload("res://kite_gate/kite_parts.gd")
const KiteMoves = preload("res://kite_gate/kite_moves.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const SOLID_HALF := 0.67
const BATTLE_HP := 900
const ENTRY_Z := -9.0
var _actor := KiteActor.new()
var _moves := KiteMoves.new()
var _trails: KiteTrails
var _fx_id := 0
var _fx_end := 1.0
var _flight_settling := false
var _airborne_last := false
var _visual_dt := 0.0
var _sockets := KiteParts.new()
var _corners := PackedVector3Array()
var _shared_ready := false
var _live := false
var _finished := false
var _pending_contact: Dictionary = {}
var _caption: Label
var _integrity: Label
var _music: AudioStreamPlayer
var _debug_toggle: Button
var _debug_panel: GridContainer
var _debug_auto: Button
var _last_status := ""
var _last_action := ""
var _outside_camera := false
var _camera_reacquire := 1.0
var _entry_yaw := 0.0
var _entry_radius := 9.0
var _entry_focus := Vector2.ZERO
# Only move 14 may borrow the player; no parenting, timer, static or second physics loop.
var _grab_held := false
var _grab_contact_offset := Vector3.ZERO
var _grab_begin_frame := 0.0
var _grab_count := 0
var _grab_impacts := 0
const GRAB_PAD_R := Vector3(.034897,-.233556,.051306)
const GRAB_CHEST_HEIGHT := 1.34
var _grab_contact_attempted := false
var _grab_sway := 0.
var _grab_yaw_offset := 0.
var _grab_display_heading := 0.
var _grab_displaying := false
var _grab_camera_y := 0.
var _ram_chain_active := false
var _ram_age := 0.0
var _ram_count := 0
var _ram_local_pause := 0.0
var _ram_direction := Vector3.ZERO
var _ram_offset := Vector3.ZERO
var _ram_damage := 0.0
var _ram_visual_side := 0.0
var _ram_face_side := 0.0
var _ram_attitude: Node3D

func _ready() -> void:
    if not _actor.load_model(TARGET_BASE_HEIGHT):
        _actor.free()
        _sockets.free()
        push_error("KITE: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _shared_ready = true
    super._ready()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_battle_labels()
    _make_kite_controls(_caption.get_parent())
    _refresh_labels()
    _refresh_integrity()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()

func _exit_tree() -> void:
    if _shared_ready:
        _drop_grab()
        _clear_ram_chain(false)
        _end_move_fx()
        _moves.stop()
        super._exit_tree()

func _record_sera_save(method: String, arguments: Array = []) -> void:
    # A KITE sortie does not count as training or unlock another boss's loot.
    if method == "record_game_time":
        super._record_sera_save(method, arguments)

func _target_health_cap() -> int:
    return BATTLE_HP

func _build_target() -> void:
    target_hp = _target_health_cap()
    var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z),
        Vector3(2.0 * SOLID_HALF, 2.9, 2.0 * SOLID_HALF), TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_material = target_mesh.material_override as StandardMaterial3D
    target_collider = scaffold.collider
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    target.add_child(_actor)
    _sockets.name = "KiteSockets"
    target_parts = _sockets
    target.add_child(_sockets)
    _sockets.bind(_actor.joints.Chest, _actor.joints.Pelvis, _actor.joints.Wing_L, _actor.joints.Wing_R)
    var trail_parts := {}
    for node in _actor.model.find_children("*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        WorldCelShading.apply_imported_character_surfaces(mesh)
        _sockets.register_mesh(mesh)
        trail_parts[String(mesh.name)] = mesh
        trail_parts[String(mesh.name).replace("_",".")] = mesh
    _ram_attitude = _actor.model.find_child("Keel",true,false) as Node3D
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    _moves.setup(self, target, _actor, Vector3(player.position.x,0,player.position.z))
    _trails = KiteTrails.new()
    _trails.name = "KiteMotionTrails"
    add_child(_trails)
    _trails.bind_parts(trail_parts)
    _sample_kite()

# Compatibility sink for the inherited, hidden training HUD signals. No
# training projectile pool, timer, autonomous AI or physics callback exists.
class InactiveTrainingBridge extends Node3D:
    var can_fire := false
    func set_attack_type(_kind: int) -> void: pass
    func trigger_attack() -> void: pass
    func set_auto_fire(_on: bool) -> void: pass
    func set_head_destroyed(_gone: bool) -> void: pass
    func clear_live_attacks() -> void: pass

func _build_enemy_shooter() -> void:
    enemy_shooter = InactiveTrainingBridge.new()
    enemy_shooter.name = "InactiveTrainingBridge"
    enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED
    add_child(enemy_shooter)

func begin_mission_battle() -> void:
    if not _shared_ready or _live or _finished or _returning_to_nexus:
        return
    _live = true
    _moves.begin()
    if ResourceLoader.exists(MUSIC, "AudioStream"):
        var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStream
        if track != null:
            _music = AudioStreamPlayer.new()
            _music.name = "KiteBattleMusic"
            _music.stream = track
            _music.volume_db = -8.0
            _music.finished.connect(_music.play.bind(0.0))
            add_child(_music)
            _music.play()

func _make_battle_labels() -> void:
    var layer := CanvasLayer.new()
    layer.name = "KiteStatus"
    layer.layer = 30
    add_child(layer)
    _caption = _make_kite_label(layer, 186.0, 20, Color("#f0f8ff"))
    _integrity = _make_kite_label(layer, 216.0, 17, Color("#a4e4f5"))

func _make_kite_label(layer: CanvasLayer, top: float, size_px: int, tint: Color) -> Label:
    var line := Label.new()
    line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    line.add_theme_font_override("font", LaboTypography.equipment_font())
    line.add_theme_font_size_override("font_size", size_px)
    line.add_theme_color_override("font_color", tint)
    line.add_theme_color_override("font_outline_color", Color("#17252f"))
    line.add_theme_constant_override("outline_size", 4)
    layer.add_child(line)
    line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    line.offset_top = top
    line.offset_bottom = top + 30.0
    return line

func _refresh_labels() -> void:
    if _caption == null or _finished:
        return
    var action := _moves.title()
    if part_break_remaining > 0.0:
        action = "翼破壊"
    elif stagger_remaining > 0.0:
        action = "よろけ"
    if action != _last_action or _caption.text.is_empty():
        _last_action = action
        _caption.text = "KITE   /   " + (action if not action.is_empty() else "カイト")

func _refresh_integrity() -> void:
    if _integrity == null:
        return
    var status := _sockets.status_line()
    if _last_status != status:
        _last_status = status
        _integrity.text = "WING     " + status

func _sample_kite() -> void:
    if not _moves.dirty:
        return
    # Presentation node only; the target that owns movement and aim is not rotated here.
    _actor.position = Vector3.ZERO
    _actor.basis = Basis(Vector3.UP,_moves.hover_visual_yaw)
    _actor.clear_hover_joints()
    if _moves.link_alpha < 1.0:
        _actor.apply_frame_linked(_moves.last_pose_id,_moves.pose_frame,_moves.link_alpha)
    else:
        _actor.apply_frame(_moves.last_pose_id,_moves.pose_frame)
    _actor.apply_hover(_moves.hover_lift,_moves.hover_lean,_moves.hover_flight,_moves.hover_drift,_moves.hover_gaze,_moves.hover_shape,_moves.hover_tail,_moves.hover_low_tuck,_moves.hover_guard_stance,_moves.hover_forward_keel)
    var authored := _actor.transform
    _present_ram_attitude()
    # Freeze original U73 hit volumes, wing lock positions, and camera
    # envelope before overriding the render pose. Do not recalculate them
    # from the new position of the visible geometry.
    _sockets.sync_volumes()
    _measure_kite()
    _sockets.render_pose_separated = _present_ram_triangle(authored)
    _moves.dirty = false

func _present_ram_attitude() -> void:
    if _moves.id != 12 or (_moves.phase != "attack" and _moves.phase != "end"):
        _ram_visual_side = 0.0
        return
    var f := _moves.framef
    var weight := smoothstep(154.0,KiteMoves.RAM_FAST_FROM,f) * (1.0-smoothstep(KiteMoves.RAM_FAST_TO,196.0,f))
    var travel := _ram_direction if _ram_chain_active else _moves.ram_travel
    if weight <= .00001 or travel.is_zero_approx() or _ram_attitude == null or camera == null:
        return
    # Yaw the nose crosswise, not the hit root. Bank about the direction of
    # travel. Pick the screen-facing rear once, not on each camera crossing.
    var side := travel.cross(Vector3.UP).normalized()
    # Predict the eye at the on-screen strike, not the bearing between the
    # camera and the airframe while it is still far outside the picture.
    # While offscreen, allow a late-guided path to settle its camera-facing
    # flank. Pin the side well before re-entry so it never flips in frame.
    if is_zero_approx(_ram_visual_side) or f <= 165.0:
        var near_hit := player.global_position
        var mesh_offset := _moves._actor.root_at(12,173.25)-_moves._first_contact
        near_hit += mesh_offset.rotated(Vector3.UP,_moves._bearing)
        near_hit.y = _ram_attitude.global_position.y
        var eye := (camera.global_position-near_hit).normalized()
        var side_score := side.dot(eye)
        if is_zero_approx(_ram_visual_side) or absf(side_score) > .025:
            _ram_visual_side = -1.0 if side_score >= 0.0 else 1.0
    var nose := side*_ram_visual_side
    var laid := Basis(Vector3.UP.cross(nose),Vector3.UP,nose)
    var plus := Basis(travel,deg_to_rad(75.0))*laid
    var minus := Basis(travel,deg_to_rad(-75.0))*laid
    # The chosen backward normal is up as well as toward the initial camera
    # side. Keeping the bank sign independent of the camera prevents flips.
    var wanted := plus if plus.z.y < minus.z.y else minus
    var pivot := _ram_attitude.global_position
    var rotate := wanted*_ram_attitude.global_basis.orthonormalized().transposed()
    var blend := Basis.IDENTITY.slerp(rotate,weight)
    _actor.global_basis = blend*_actor.global_basis
    _actor.global_position += pivot-_ram_attitude.global_position

func _present_ram_triangle(authored: Transform3D) -> bool:
    if _moves.id != 12 or (_moves.phase != "attack" and _moves.phase != "end"):
        _ram_face_side = 0.0
        return false
    var f := _moves.framef
    var weight := smoothstep(154.0,KiteMoves.RAM_FAST_FROM,f) * (1.0-smoothstep(KiteMoves.RAM_FAST_TO,196.0,f))
    var travel := _ram_direction if _ram_chain_active else _moves.ram_travel
    travel.y = 0.0
    if weight <= .00001 or travel.is_zero_approx() or _ram_attitude == null or camera == null:
        return false
    travel = travel.normalized()
    var cross_track := Vector3.UP.cross(travel).normalized()
    # Choose which edge banks toward the eye before the visible segment,
    # then hold it through the pass (never flip over during a visible pass).
    if is_zero_approx(_ram_face_side) or f <= 165.0:
        var eye_to_cross := (camera.global_position-player.global_position).dot(cross_track)
        if is_zero_approx(_ram_face_side) or absf(eye_to_cross) > .15:
            _ram_face_side = 1.0 if eye_to_cross >= 0.0 else -1.0
    # Canonical Keel's pointed tip is local +Z, its dorsal plate is +Y.
    # From the horizontal plate, bank 60deg about +Z toward the camera.
    var face := (Vector3.UP*cos(PI/3.0) + cross_track*_ram_face_side*sin(PI/3.0)).normalized()
    var wanted := Basis(face.cross(travel),face,travel)
    _actor.transform = authored
    var pivot := _ram_attitude.global_position
    var rotate := wanted*_ram_attitude.global_basis.orthonormalized().transposed()
    _actor.global_basis = Basis.IDENTITY.slerp(rotate,weight)*_actor.global_basis
    _actor.global_position += pivot-_ram_attitude.global_position
    return true

func _grip_pads() -> PackedVector3Array:
    return PackedVector3Array([(_actor.joints.GrabR as Node3D).to_global(GRAB_PAD_R)])

func _try_grab(direction: Vector3) -> void:
    if _grab_contact_attempted or _grab_held or damage_reaction_active or down_remaining > 0. or player_hp<=0. or _moves.id!=14:
        return
    # Only a real RIGHT knuckle may attach. The left limb is a stabilizer.
    var pad := _grip_pads()[0]
    var foot := player.global_position
    var p := Geometry3D.get_closest_point_to_segment(pad,foot+Vector3.UP*.40,foot+Vector3.UP*1.68)
    if p.distance_to(pad) > .34:
        return
    _grab_contact_attempted=true
    # A held guard uses its standard shield/block path (no grab); an active
    # evasive action escapes. No teleport on miss, and no damage at the catch.
    if step_active or back_somersault_active or jump_active or landing_active:
        return
    if guard_active:
        _on_enemy_projectile_hit(foot,direction,false,2,false,.50)
        return
    _begin_damage_reaction(direction)
    if not damage_reaction_active:
        return
    _grab_contact_offset = foot-pad+Vector3.UP*GRAB_CHEST_HEIGHT
    _grab_display_heading=player.rotation.y
    _grab_displaying=true
    _grab_begin_frame = _moves.framef
    _grab_held = true
    _grab_count += 1

func _drop_grab() -> void:
    if not _grab_held:
        return
    _grab_held = false
    _grab_contact_offset = Vector3.ZERO
    damage_reaction_active = false
    damage_knockback_direction = Vector3.ZERO
    damage_knockback_elapsed = 0.
    passive_fall_velocity = 0.
    if is_instance_valid(rig) and bool(rig.get("loading_ok")):
        rig.call("finish_damage",false)

func _carry_grab() -> void:
    if not _live or _finished or _returning_to_nexus or _moves.id!=14 or _moves.phase!="attack" or player_hp<=0.0 or target_hp<=0:
        _drop_grab()
        return
    var pad := _grip_pads()[0]
    var f := _moves.framef
    # Small fore/aft lean only. The capsule remains upright, with no rebound
    # teleport when control returns to the shared controller.
    var goal := pad-Vector3.UP*GRAB_CHEST_HEIGHT
    # Blend out the real catch offset instead of teleporting a marginal hit onto a socket.
    goal += _grab_contact_offset*(1.-smoothstep(_grab_begin_frame,_grab_begin_frame+9.,f))
    var step := goal-player.global_position
    _move_player_swept(Vector3(step.x,0.,step.z),true)
    if Vector2(player.global_position.x-goal.x,player.global_position.z-goal.z).length()>.35:
        _drop_grab()
        return
    player.global_position.y=maxf(0.,goal.y)
    player.velocity=Vector3.ZERO
    if f >= 141. and player.global_position.y <= .045:
        player.global_position.y=0.
        var direction := damage_knockback_direction
        _drop_grab()
        _grab_impacts += 1
        _moves.wind.begin_grab_dust(player.global_position,direction)
        _on_enemy_projectile_hit(player.global_position,direction,false,2,false,33.0/float(ENEMY_ATTACK_HP_DAMAGE[2]))
    elif f>147.:
        _drop_grab()

func _resolve_passive_vertical_motion(dt: float, before_y: float, owns: bool) -> void:
    if _grab_held:
        passive_fall_velocity=0.
        player.position.y=before_y
        return
    super._resolve_passive_vertical_motion(dt,before_y,owns)

func _physics_process(delta: float) -> void:
    super._physics_process(delta)
    if _moves.wind != null:
        _moves.wind.advance_grab_dust(delta)
    if not is_instance_valid(player) or not is_instance_valid(rig):
        return
    var yaw_angle := 0.0
    var bank_angle := 0.0
    if _grab_held and _moves.id==14:
        var f := _moves.framef
        var blend := smoothstep(60.,75.,f)*(1.-smoothstep(131.,139.,f))
        yaw_angle = deg_to_rad(-40.)*blend*smoothstep(78.,112.,f)
        bank_angle = deg_to_rad(-13.)*blend*sin(clampf((f-68.)/70.,0.,1.)*PI)
    _grab_yaw_offset = move_toward(_grab_yaw_offset,yaw_angle,delta*3.7)
    _grab_sway = move_toward(_grab_sway,bank_angle,delta*3.2)
    # Smooth visual heading independently of the collision capsule and usual lock.
    if _grab_displaying:
        var target_angle := player.rotation.y+_grab_yaw_offset
        _grab_display_heading = rotate_toward(_grab_display_heading,target_angle,delta*3.1)
        rig.rotation.y = angle_difference(player.rotation.y,_grab_display_heading)
        rig.rotation.z = _grab_sway
        if not _grab_held and absf(rig.rotation.y)<.006 and absf(_grab_sway)<.006 and absf(_grab_yaw_offset)<.006:
            rig.rotation.y=0.
            rig.rotation.z=0.
            _grab_displaying=false

func _clear_ram_chain(exiting: bool) -> void:
    if not _ram_chain_active:
        return
    _ram_chain_active = false
    _ram_local_pause = 0.0
    _pending_contact = {}
    if exiting and _moves.id == 12 and _moves.phase == "attack":
        _moves.release_ram_capture()
    # Release into the tail of the standard recovery, not another full push.
    if damage_reaction_active:
        damage_knockback_elapsed = DAMAGE_KNOCKBACK_DURATION*float(part_stats.get("damage_time_mult",1.0))*.76

func _advance_ram_chain(delta: float) -> void:
    _ram_age += delta
    # Let the last scheduled pulse occur at 1.3 s and finish its own pause.
    if _ram_age >= KiteMoves.RAM_DURATION+KiteMoves.RAM_HITSTOP-.00001:
        _clear_ram_chain(true)
        return
    _ram_local_pause = maxf(0.0,_ram_local_pause-delta)
    if _ram_count < KiteMoves.RAM_HITS and _ram_age >= KiteMoves.RAM_PULSE*_ram_count-.00001:
        _ram_local_pause = KiteMoves.RAM_HITSTOP
        _pending_contact = {"ram_repeat":true}
    # Only Kite pauses, not the clock, camera or the player's collision push.
    if _ram_local_pause > .00001:
        _visual_dt = 0.0
    else:
        _moves.follow_ram_capture(player.global_position+_ram_offset,delta)
        var beat := fmod(_ram_age,KiteMoves.RAM_PULSE)/KiteMoves.RAM_PULSE
        # Small authored pose motion between pauses, with no contact events.
        _moves.pose_frame = _moves.framef + sin(PI*beat)*.50

func _advance_damage_knockback(delta: float) -> void:
    if _grab_held:
        _carry_grab()
        return
    if not _ram_chain_active:
        super._advance_damage_knockback(delta)
        return
    _move_player_swept(_ram_direction*(2.65*float(part_stats.get("damage_push_mult",1.0))*delta),true)

func _request_return_to_nexus() -> void:
    _drop_grab()
    _clear_ram_chain(false)
    super._request_return_to_nexus()

func _advance_target_motion(delta: float) -> void:
    _pending_contact = {}
    _visual_dt = 0.0
    if not _live or _returning_to_nexus:
        _drop_grab()
        _clear_ram_chain(false)
        return
    # Once the jaws close on empty air (or a guard), recover instead of miming a throw.
    if _moves.id!=14 or _moves.phase!="attack":
        _grab_contact_attempted=false
    if _moves.id==14 and _moves.phase=="attack" and _moves.framef>=62.0 and _moves.framef<66.0 and not _grab_held:
        _end_move_fx()
        _moves.interrupt(_sockets.is_intact(KiteParts.LEFT),_sockets.is_intact(KiteParts.RIGHT))
        return
    var stunned := stagger_remaining > 0.0 or part_break_remaining > 0.0
    if _ram_chain_active:
        if stunned:
            _drop_grab()
            _clear_ram_chain(false)
            _end_move_fx()
            _moves.interrupt(_sockets.is_intact(KiteParts.LEFT),_sockets.is_intact(KiteParts.RIGHT))
            return
        else:
            _visual_dt = delta
            _advance_ram_chain(delta)
            return
    if hit_stop_remaining > 0.0:
        return
    if not stunned:
        _visual_dt = delta
    _pending_contact = _moves.advance(delta, player.global_position,
        _sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT), stunned)
    if not stunned and _moves.id==14 and _moves.phase=="attack" and _moves.framef>=50. and _moves.framef<62. and not _grab_contact_attempted:
        var forward := Vector3.BACK.rotated(Vector3.UP,target.rotation.y)
        _pending_contact = {"id":14,"direction":forward}

func _finalize_target_pose(_delta: float) -> void:
    # Remove the dummy's bob before touching the rig or querying lock geometry.
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = _moves.hover_lift
    _sample_kite()
    _advance_move_fx()
    var lift_preview := 0.
    if _moves.id==14 and _moves.phase=="attack" and _grab_held:
        lift_preview=2.0*smoothstep(68.,105.,_moves.framef)*(1.-smoothstep(124.,147.,_moves.framef))
    _grab_camera_y=move_toward(_grab_camera_y,lift_preview,maxf(0.,_delta)*5.9)
    if _moves.passing:
        if target_collider.collision_layer != 0:
            target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0:
        # A passing chassis never turns solid on top of the player's capsule.
        var p := target.to_local(player.global_position)
        var clearance := Vector2(maxf(0.0, absf(p.x) - SOLID_HALF), maxf(0.0, absf(p.z) - SOLID_HALF))
        if clearance.length() > PLAYER_COLLISION_RADIUS + 0.025:
            target_collider.collision_layer = TARGET_COLLISION_LAYER
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
    if not _outside_camera and _moves.id == 12 and _moves.phase == "attack" and _moves.framef >= 32.0:
        _outside_camera = true
        _entry_yaw = camera_yaw
        _entry_radius = clampf(camera_radius,6.5,12.0)
        _entry_focus = camera_focus_follow_xz - Vector2(player.position.x,player.position.z)
    elif _outside_camera and (_moves.id != 12 or _moves.phase != "attack"):
        # Ownership ends with THIS attack, never with a distance threshold that
        # can also leave the next move offscreen. Reframe in the intermove rest.
        _outside_camera = false
        _camera_reacquire = 0.0
    elif not _outside_camera and _camera_reacquire < 1.0:
        _camera_reacquire = minf(1.0,_camera_reacquire+maxf(0,_delta)/0.40)
    _refresh_labels()

func _end_move_fx(natural: bool = false) -> void:
    if _fx_id == 0 and not _flight_settling:
        return
    _trails.stop()
    _flight_settling = natural and _moves.wind.is_flight_scattering()
    if not _flight_settling:
        _moves.wind.end_flight()
    _fx_id = 0
    _airborne_last = false

func _is_authored_flight(n: int,f: float) -> bool:
    match n:
        5: return f >= 43 and f <= 117
        6: return f >= 44 and f <= 121
        7: return f <= 185
        8: return f <= 61
        14: return f >= 36 and f <= 139
        12: return f >= 169 and f <= 188
    return false

func _advance_move_fx() -> void:
    if _moves.phase != "attack" and _moves.phase != "end":
        if _fx_id != 0:
            _end_move_fx(_moves.phase == "idle")
        if _flight_settling and _visual_dt > 0.0:
            _moves.wind.set_flight_sample(Vector3.ZERO,_visual_dt,false)
            if not _moves.wind.is_flight_scattering():
                _end_move_fx()
        return
    var n := _moves.id
    if _ram_chain_active and n == 12 and _fx_id == 12:
        _trails.discard_detached_ram_tail()
    if _visual_dt <= 0.0:
        return
    if n != _fx_id:
        _end_move_fx()
        _trails.begin_attack(n)
        _moves.wind.begin_flight(n)
        _fx_id = n
        _fx_end = maxf(1.0,float(_actor.clip_info(n).frames)-1.0)
    var air := _is_authored_flight(n,_moves.framef)
    if air or _airborne_last or _moves.wind.is_flight_scattering():
        var chest := _actor.joints.Chest as Node3D
        _moves.wind.set_flight_sample(chest.global_position,_visual_dt,air)
    _airborne_last = air
    _trails.sample_motion(_moves.framef/_fx_end,_visual_dt)

func _update_enemy_fire_eligibility() -> void:
    # Guard state is now up to date. Consume this tick's single contact via
    # SERA's existing shield costs, armor, hit reaction and knockout path.
    if _pending_contact.is_empty():
        return
    var hit := _pending_contact
    _pending_contact = {}
    if not _live or _returning_to_nexus or target_hp <= 0 or player_hp <= 0.0:
        return
    var base_damage := float(ENEMY_ATTACK_HP_DAMAGE[2])
    if bool(hit.get("ram_repeat",false)):
        if _ram_chain_active:
            _ram_count += 1
            _on_enemy_projectile_hit(player.global_position,_ram_direction,false,2,true,_ram_damage/base_damage)
        return
    if int(hit.id)==14:
        _try_grab(hit.direction)
        return
    var raw := float(hit.damage)
    var is_ram := int(hit.id)==12
    var before := player_hp
    # A first guard receives exactly the original shield cost. Only a hit
    # that really lowers HP can own the remaining pulses.
    var per_ram := raw/float(KiteMoves.RAM_HITS)
    _on_enemy_projectile_hit(player.global_position,hit.direction,false,2,false,(per_ram if is_ram and not guard_active else raw)/base_damage)
    if not is_ram or player_hp >= before or player_hp <= 0.0 or not _live or down_remaining > 0.0:
        return
    if not damage_reaction_active:
        _begin_damage_reaction(hit.direction)
    if not damage_reaction_active:
        return
    _ram_chain_active = true
    _ram_age = 0.0
    _ram_count = 1
    _ram_damage = per_ram
    _ram_local_pause = KiteMoves.RAM_HITSTOP
    _ram_direction = hit.direction
    _ram_offset = target.global_position-player.global_position
    damage_knockback_direction = _ram_direction
    damage_knockback_elapsed = 0.0

func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
    _refresh_integrity()
    if bool(result.get("broken",false)):
        _actor.set_broken_wings(not _sockets.is_intact(KiteParts.LEFT),not _sockets.is_intact(KiteParts.RIGHT))
        _moves.dirty = true
    if target_hp <= 0:
        _finish_sortie("KITE   /   撃破")
    elif bool(result.get("broken", false)) or (stagger_remaining > 0.0 and before <= 0.0):
        _drop_grab()
        _clear_ram_chain(false)
        _pending_contact = {}
        _end_move_fx()
        _moves.interrupt(_sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT))
        _refresh_labels()
    return result

func _tick_target_respawn(_delta: float) -> void:
    # A sortie has one boss life. The next deployment instantiates a new rig.
    if target_hp <= 0:
        _finish_sortie("KITE   /   撃破")

func _begin_training_ko() -> void:
    if not _finished:
        _drop_grab()
        _clear_ram_chain(false)
        super._begin_training_ko()
        _finish_sortie("作戦終了")

func _finish_sortie(message: String) -> void:
    if _finished:
        return
    _finished = true
    _drop_grab()
    _clear_ram_chain(false)
    _live = false
    _end_move_fx()
    _moves.stop()
    if _debug_panel != null:
        _debug_panel.hide()
        _debug_toggle.hide()
    _pending_contact = {}
    _caption.text = message
    _integrity.text = "WING     " + _sockets.status_line()
    set_physics_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    await get_tree().create_timer(2.0, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()

func _acquire_stable_camera_part(delta: float, current_broken: bool) -> void:
    # main.gd calls this only after the last buffered hit/link window.
    # Reacquisition goes through BODY once, even in MANUAL mode.
    if current_broken:
        locked_target_part_id = ""
        auto_lock_initialized = true
        auto_lock_pending_part = ""
        auto_lock_pending_elapsed = 0.0
        return
    super._acquire_stable_camera_part(delta, false)

func _switch_lock_screen_direction(direction: int) -> void:
    if direction == 0 or auto_lock_enabled or camera == null or not _live:
        return
    if _combo_lock_retention_active() or training_ko_remaining > 0.0:
        return
    # Shared manual selection uses "" as its no-result sentinel. KITE needs
    # BODY as an explicit selectable entry between the two wing roots.
    var order: Array[String] = [""]
    var screen_x := {"": camera.unproject_position(_sockets.get_part_aim_world("")).x}
    for id in KiteParts.WINGS:
        if not _sockets.is_intact(id):
            continue
        var aim := _sockets.get_part_aim_world(id)
        if camera.is_position_behind(aim):
            continue
        var x := camera.unproject_position(aim).x
        var index := 0
        while index < order.size() and screen_x[order[index]] <= x:
            index += 1
        order.insert(index, id)
        screen_x[id] = x
    var current := order.find(locked_target_part_id)
    if current < 0:
        locked_target_part_id = ""
    else:
        locked_target_part_id = order[posmod(current + signi(direction), order.size())]
    manual_part_lock_active = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    _update_target_marker_projection()

func _current_lock_aim_world() -> Vector3:
    return camera_target_render_position + _sockets.get_part_local_aim(locked_target_part_id)

func _target_hit_aabb() -> AABB:
    return _sockets.get_part_aabb("")

func _distance_to_cube_surface(pos: Vector3) -> float:
    var box := _target_hit_aabb()
    var nearest := pos.clamp(box.position, box.end)
    return Vector2(nearest.x - pos.x, nearest.z - pos.z).length()

func _distance_to_attack_target_surface(pos: Vector3) -> float:
    # Retain the usual reach, but keep the horizontal assist from awarding
    # ground strikes on a chassis that has already cleared the player.
    var distance := super._distance_to_attack_target_surface(pos)
    var id := locked_target_part_id if _locked_part_hit_volume_available() else ""
    var vertical := maxf(0.0, _sockets.get_part_aabb(id).position.y - pos.y - PLAYER_COLLISION_HEIGHT)
    return Vector2(distance, vertical).length()

func _visible_hit_surface(hit: Vector3) -> Vector3:
    var box := _target_hit_aabb()
    return hit.clamp(box.position, box.end)

func _measure_kite() -> void:
    # Store offsets once per physics sample. A missing tip cannot enlarge the
    # camera envelope after that wing is lost. Add a little armor clearance.
    _corners.clear()
    for point in _actor.markers:
        if point.is_visible_in_tree():
            _corners.append(point.global_position - target.global_position)

func _minimum_boost_camera_radius() -> float:
    if _outside_camera:
        return _entry_radius
    var safe := super._minimum_boost_camera_radius()
    var area := get_viewport().get_visible_rect().size
    if _corners.is_empty() or area.x <= 1.0 or area.y <= 1.0:
        return safe
    var aspect := area.x / area.y
    var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h := tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan_v
        tan_v = tan_h / aspect
    var radial := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var scale_factor := radial.length()
    var outward := radial / scale_factor
    var right := camera.global_basis.x.normalized()
    var up := camera.global_basis.y.normalized()
    var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP + _grab_camera_y,
        camera_focus_follow_xz.y)
    for offset in _corners:
        safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + offset,
            focus, right, up, outward, scale_factor, tan_h, tan_v, 0.056, 0.205, TARGET_FRAME_BOTTOM))
    return safe

func _adaptive_camera_yaw(player_bearing: float, delta: float) -> float:
    # Preserve the player's reference direction through the crossing. Track
    # the departing target gradually, using the same continuous frame fit.
    if _outside_camera:
        return _entry_yaw
    if _moves.passing and _moves.phase == "attack":
        return camera_yaw
    var desired := super._adaptive_camera_yaw(player_bearing, delta)
    return rotate_toward(camera_yaw, desired, deg_to_rad(115.0) * delta)

func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
    return _adaptive_camera_yaw(player_bearing, delta)

func _enforce_screen_edge(bearing: float, delta: float) -> void:
    if not _moves.passing and not _outside_camera and _camera_reacquire >= 1.0:
        super._enforce_screen_edge(bearing, delta)

# Do not let the general full-frame rule zoom out to keep the intentionally
# offscreen move in frame. The player's own physics/input are never paused.
func _desired_camera_follow_focus_xz() -> Vector2:
    if _outside_camera:
        return Vector2(camera_player_render_position.x,camera_player_render_position.z)+_entry_focus
    var desired := super._desired_camera_follow_focus_xz()
    if _camera_reacquire < 1.0:
        var from := Vector2(camera_player_render_position.x,camera_player_render_position.z)+_entry_focus
        return from.lerp(desired,smoothstep(0,1,_camera_reacquire))
    return desired

func _place_camera() -> void:
    if _outside_camera:
        camera_radius = _entry_radius
        camera_follow_radius = _entry_radius
        camera_fit_radius_floor = _entry_radius
        camera_yaw = _entry_yaw
    if not _outside_camera and _camera_reacquire < 1.0:
        var requested := camera_radius
        camera_radius = lerpf(_entry_radius,requested,smoothstep(0,1,_camera_reacquire))
        super._place_camera()
        camera_radius = requested
    else:
        super._place_camera()
    if _grab_camera_y>0.:
        # Translate the already placed fight camera/focus together. No cut,
        # roll or independent look-at and no changes to non-grab cameras.
        camera.position.y += _grab_camera_y

func _fit_full_frame() -> void:
    if _outside_camera:
        return
    if _camera_reacquire < 1.0:
        camera_fit_radius_floor = _minimum_boost_camera_radius()+CAMERA_FIT_RADIUS_RESERVE
        camera_radius = maxf(camera_follow_radius,camera_fit_radius_floor)
        return
    super._fit_full_frame()

func _relax_camera_fit_radius(dt: float) -> void:
    if not _outside_camera and _camera_reacquire >= 1.0:
        super._relax_camera_fit_radius(dt)

func _make_kite_controls(layer: CanvasLayer) -> void:
    _debug_toggle = Button.new()
    _debug_toggle.name = "KiteDebugToggle"
    _debug_toggle.text = "技デバッグ"
    _debug_toggle.focus_mode = Control.FOCUS_NONE
    _debug_toggle.add_theme_font_override("font",LaboTypography.equipment_font())
    _debug_toggle.add_theme_font_size_override("font_size",18)
    layer.add_child(_debug_toggle)
    _debug_toggle.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    _debug_toggle.offset_left = -146
    _debug_toggle.offset_right = -14
    _debug_toggle.offset_top = 239
    _debug_toggle.offset_bottom = 285
    _debug_toggle.pressed.connect(_toggle_kite_debug)

func _toggle_kite_debug() -> void:
    if not _live or _finished or _returning_to_nexus:
        return
    if _debug_panel == null:
        _debug_panel = GridContainer.new()
        _debug_panel.name = "KiteDebugPanel"
        _debug_panel.columns = 2
        _debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
        _debug_toggle.get_parent().add_child(_debug_panel)
        _debug_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
        _debug_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        _debug_panel.offset_left = -458
        _debug_panel.offset_right = -14
        _debug_panel.offset_top = 290
        _debug_panel.offset_bottom = 290
        _debug_auto = _kite_button("ModeAuto","",_select_kite.bind(0))
        var spacer := Control.new()
        spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _debug_panel.add_child(spacer)
        for n in range(1,_actor.clip_count()+1):
            if _actor.clip_info(n).is_empty(): continue
            _kite_button("Move%02d"%n, "%02d  %s"%[n,_moves.clip_name(n)], _select_kite.bind(n))
    else:
        _debug_panel.visible = not _debug_panel.visible
    _refresh_kite_ui()

func _kite_button(key: String, caption: String, callback: Callable) -> Button:
    var b := Button.new()
    b.name = key
    b.text = caption
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(164,45)
    b.add_theme_font_override("font",LaboTypography.equipment_font())
    b.add_theme_font_size_override("font_size",17)
    _debug_panel.add_child(b)
    b.pressed.connect(callback)
    return b

func _select_kite(n: int) -> void:
    if not _live or _finished or _returning_to_nexus or not _debug_panel.visible:
        return
    if _moves.id==14 and _moves.phase=="attack":
        _drop_grab()
        _end_move_fx()
        _moves.interrupt(_sockets.is_intact(KiteParts.LEFT),_sockets.is_intact(KiteParts.RIGHT))
    if n == 0:
        _moves.set_automatic(not _moves.automatic)
    else:
        _moves.select_attack(n)
        _debug_panel.hide()
    _refresh_kite_ui()

func _refresh_kite_ui() -> void:
    if _debug_panel == null:
        return
    _debug_auto.text = "自動選択  ON" if _moves.automatic else "自動選択  OFF"
    _debug_toggle.text = "閉じる" if _debug_panel.visible else ("技デバッグ" if _moves.automatic else "技選択")

func _pointer_on_step_hud(pos: Vector2) -> bool:
    # Reserve only the explicit panel/toggle hit areas; buttons get the real
    # GUI event, and no corresponding SERA attack/drag is synthesized.
    if _debug_toggle != null and _debug_toggle.is_visible_in_tree() and _debug_toggle.get_global_rect().has_point(pos):
        return true
    if _debug_panel != null and _debug_panel.is_visible_in_tree() and _debug_panel.get_global_rect().has_point(pos):
        return true
    return super._pointer_on_step_hud(pos)
