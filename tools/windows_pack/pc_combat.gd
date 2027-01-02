extends RefCounted
## Called by the Windows input layer before the battle physics tick.
## Only the actor's existing request methods may begin an attack, guard or step.
const Sectors = preload("res://scripts/flick_direction_policy.gd")
var world: Node
var moving := false
var charging := false
var guarding := false
var held_off := false

func bind(node: Node) -> void:
    reset()
    world = node

func live() -> bool:
    return is_instance_valid(world) and world.is_inside_tree() and world.is_node_ready() \
        and world.is_processing_input() and world.can_process() and not world._returning_to_nexus \
        and world.training_ko_remaining <= 0.0 and world.player_hp > 0.0 \
        and not world.get("_finished") and not world.get("_mission_entry_pending") \
        and world.get("_validation_result") == null and is_instance_valid(world.rig) \
        and is_instance_valid(world.touch_ui) and is_instance_valid(world.player)

func _mouse_owned() -> bool:
    return world.mouse_down or world.current_touch >= 0

func _release_stick() -> void:
    if not moving and not charging:
        return
    moving = false
    charging = false
    if not is_instance_valid(world) or not world.is_inside_tree() or _mouse_owned():
        return
    # A return to centre must never be classified as a tap, slash or step.
    world.direction_input = Vector2.ZERO
    world.gesture_active = false
    world.arms_drag = false
    world.bash_flick_candidate = false
    world.side_kick_flick_candidate = false
    world.kick_touch_started_in_window = false
    world.jump_flick_samples.clear()
    if is_instance_valid(world.touch_ui):
        world.touch_ui.call("hide_drag")
        world.touch_ui.call("set_analog_direction", Vector2.ZERO)

func _guard(value: bool) -> void:
    if value == guarding:
        return
    guarding = value
    if not is_instance_valid(world) or not world.is_inside_tree():
        return
    world.keyboard_guard_held = value
    if value:
        world._update_guard_hold()
    elif world.guard_active and not _mouse_owned():
        world._set_guard(false)

func reset() -> void:
    _release_stick()
    _guard(false)
    held_off = false

func _start() -> void:
    # Gamepad directions have a stable up axis, independent of HUD handedness.
    var screen: Vector2 = world.get_viewport().get_visible_rect().size
    world._begin_drag(screen * Vector2(0.83, 0.76))
    world.gesture_screen_forward = Vector2.UP
    world.touch_ui.call("hide_drag")

func tick(stick: Vector2, shield: bool, charge_held: bool) -> void:
    if not live() or _mouse_owned():
        reset()
        return
    if not shield:
        held_off = false
    if charging and (not charge_held or not world.gesture_active or world.damage_reaction_active):
        _release_stick()
    if charging:
        return
    if shield and not held_off:
        _release_stick()
    _guard(shield and not held_off)
    # An already deflected movement stick does not cancel a buffered combo.
    if stick == Vector2.ZERO or world.damage_reaction_active or world.guard_active \
            or world.back_somersault_active or world.step_active or world.landing_active \
            or (world.combat_state != 0 and not world._arms_keeps_drag()):
        _release_stick()
        return
    if not moving or not world.gesture_active:
        _start()
        moving = true
        world.bash_flick_candidate = false
        world.side_kick_flick_candidate = false
        world.kick_touch_started_in_window = false
    # Direction is already radially deadzoned. Keep the gesture outside the
    # touch-only guard ring even at the slowest walk speed.
    world.direction_input = stick
    world.gesture_max_travel = world.RUN_CONTROL_RADIUS
    world.pointer_location = world.pointer_origin + stick.normalized() * world.RUN_CONTROL_RADIUS

func action(kind: String, stick: Vector2, hold: bool = false) -> void:
    if not live() or _mouse_owned() or world.damage_reaction_active or world.back_somersault_active:
        return
    if kind == "left" or kind == "right":
        world._switch_lock_screen_direction(-1 if kind == "left" else 1)
        return
    if charging and kind != "step":
        return
    _release_stick()
    if kind == "attack":
        if world.guard_active:
            held_off = true
            _guard(false)
            world._start_bash()
        elif world._start_attack():
            world.touch_ui.call("acknowledge_combo_tap")
        return
    var direction := stick.normalized()
    if direction == Vector2.ZERO:
        direction = Vector2.DOWN if kind == "step" else Vector2.UP
    if guarding:
        _guard(false)
        held_off = true
    if world.guard_active:
        return
    if kind == "step" or world.landing_active:
        world._start_omni_step(direction)
        return
    # Use the same eligibility window and four direction sectors as _end_drag.
    # A dedicated dodge is always available independently of follow-up input.
    _start()
    moving = true
    var follow: bool = world.side_kick_flick_candidate
    var bash: bool = world.bash_flick_candidate
    var evade: bool = world._dodge_first() or world._chain_dodge()
    var sector: int = Sectors.sector_index(direction, Vector2.UP)
    if not evade and follow and hold and world._take_arms_drag(direction * 110.0):
        charging = true
        moving = false
        world.gesture_max_travel = 110.0
        world.pointer_location = world.pointer_origin + direction * 110.0
        return
    _release_stick()
    if not evade:
        if follow and world._arms_has_derives():
            if world._request_arms_derive(sector):
                return
        elif follow and sector != 0:
            world._request_combo_side_kick(direction)
            return
        if bash and sector == 0 and world._request_combo_bash():
            return
    # Honors stage-specific overrides such as the giant machine's ledge leap.
    world._start_omni_step(direction)
