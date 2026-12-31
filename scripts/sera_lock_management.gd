extends RefCounted
## Stateless lock selection/projection extracted from the v317 main.gd.
## State/attack suppression and render-frame sample ownership stay in main.
## BODY remains the empty-string ID; target_parts supplies authored hitboxes.

static func select_auto_part(parts: Node3D,
        actor_origin: Vector3, target_center: Vector3) -> String:
    # AUTO uses the SAME pair-line actor-origin test, with no debounce.
    return str(parts.call(
        "select_actor_parallel_lines_part", actor_origin, target_center))


## クアッド、ダウンバースト、ドレッドノート。各機の選択範囲を進路上でも調べる。
## lead は先読み距離。攻撃の距離と当たり判定には使わない。
static func approach_part(parts: Node3D, origin: Vector3, center: Vector3,
        motion: Vector3, previous: String, current: String, lead: float) -> String:
    var moving := not motion.is_zero_approx()
    if moving:
        var ahead := select_auto_part(parts, origin + motion * lead, center)
        if not ahead.is_empty() and ahead != current:
            var aim: Vector3 = parts.call("get_part_aim_world", ahead)
            var body: Vector3 = parts.call("get_part_aim_world", "")
            var toward := (aim - origin).slide(Vector3.UP)
            var core := (body - origin).slide(Vector3.UP)
            var alignment := toward.normalized().dot(motion)
            # 胴の正面からは、胴より進路に近いか、手前に突き出した部位だけ。
            var center_path := core.dot(motion) > 0.0 and core.cross(motion).length() < 0.65
            var nearer := toward.length() + 0.15 < core.length()
            var clearer := alignment > core.normalized().dot(motion) + 0.12
            var on_path := not center_path or toward.cross(motion).length() < 1.0
            if on_path and alignment > 0.85 and (nearer or (clearer and toward.length() < core.length() + 0.4)):
                if current.is_empty():
                    return ahead
                var here: Vector3 = parts.call("get_part_aim_world", current)
                var facing := (here - origin).slide(Vector3.UP).normalized().dot(motion)
                if alignment > facing + 0.20:
                    return ahead

    if previous.is_empty() or previous == current or not bool(parts.call("is_targetable", previous)):
        return current
    var old_aim: Vector3 = parts.call("get_part_aim_world", previous)
    var offset := (old_aim - origin).slide(Vector3.UP)
    if not current.is_empty():
        # 指を離して攻撃に移る時、隣の部位との小さな距離差では切り替えない。
        if not moving:
            var other: Vector3 = parts.call("get_part_aim_world", current)
            if offset.length() <= (other - origin).slide(Vector3.UP).length() + 0.35:
                return previous
        return current
    var inward := offset.normalized()
    var margin := lead + 0.05
    if moving and inward.dot(motion) < 0.35:
        margin = 0.22
    if select_auto_part(parts, origin + inward * margin, center) == previous:
        return previous
    return current


## 機体正面が0度。水平面で本体中心から自機への方位だけを使う。
static func bearing(frame: Transform3D, player_at: Vector3) -> float:
    var local := frame.affine_inverse() * player_at
    return rad_to_deg(atan2(local.x, local.z))


static func flank(frame: Transform3D, player_at: Vector3, parts: Node3D, prefix: String) -> String:
    var angle := bearing(frame, player_at)
    if absf(angle) < 40.0 or absf(angle) >= 140.0:
        return ""
    var id := prefix + ("_l" if angle > 0.0 else "_r")
    return id if bool(parts.call("is_targetable", id)) else ""


static func target_facing_direction(player_world: Vector3,
        boss_center: Vector3, parts: Node3D, part_id: String) -> Vector3:
    # Broken part retained during a combo still uses its authored aim point.
    var point: Vector3 = boss_center
    if parts != null and not part_id.is_empty():
        point = parts.call("get_part_aim_world", part_id)
    # Yaw only: never tilt SERA's collision root to a head or low leg.
    return Vector3(
        point.x - player_world.x, 0.0,
        point.z - player_world.z)


static func manual_screen_neighbor(direction: int, current_id: String,
        viewport_size: Vector2, view: Camera3D, parts: Node3D,
        boss_body: AABB) -> String:
    # The public main.gd wrapper guards mode, health and combo retention.
    var reference_x: float = viewport_size.x * 0.5
    if not current_id.is_empty() and bool(parts.call(
            "is_targetable", current_id)):
        var current_aim: Vector3 = parts.call(
            "get_part_aim_world", current_id)
        if not view.is_position_behind(current_aim):
            reference_x = view.unproject_position(current_aim).x

    # v291: screen-X sort with edge wrap; do not reject a part because
    # another body's hitbox crosses the camera ray. Offscreen X is valid.
    var candidates: Array = parts.call("get_visible_part_ids",
        view.global_position, boss_body)
    var forward_id: String = ""
    var forward_gap: float = INF
    var wrapped_id: String = ""
    var wrapped_x: float = INF if direction > 0 else -INF
    for raw_candidate in candidates:
        var id: String = str(raw_candidate)
        if id == current_id:
            continue
        var aim: Vector3 = parts.call("get_part_aim_world", id)
        if view.is_position_behind(aim):
            continue
        var projected: Vector2 = view.unproject_position(aim)
        var gap: float = (projected.x - reference_x) * float(direction)
        if gap > 3.0 and gap < forward_gap:
            forward_gap = gap
            forward_id = id
        if (direction > 0 and projected.x < wrapped_x) or (
                direction < 0 and projected.x > wrapped_x):
            wrapped_x = projected.x
            wrapped_id = id
    return forward_id if not forward_id.is_empty() else wrapped_id


static func reticle_projection(view: Camera3D, target_world: Vector3,
        viewport_size: Vector2) -> Dictionary:
    # The marker uses the frozen interpolated render target supplied by main.
    # Camera focus remains on the stable boss center. A valid offscreen lock
    # must show an amber EDGE marker; only the indicator is clamped.
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 \
            or view.is_position_behind(target_world):
        return {"position": Vector2.ZERO, "visible": false,
                "offscreen": false}
    var screen_position: Vector2 = view.unproject_position(target_world)
    var is_offscreen: bool = (
        screen_position.x < 0.0 or screen_position.x > viewport_size.x
        or screen_position.y < 0.0 or screen_position.y > viewport_size.y)
    var edge_margin: float = 42.0
    var safe_screen: Vector2 = Vector2(
        clampf(screen_position.x, edge_margin,
            maxf(edge_margin, viewport_size.x - edge_margin)),
        clampf(screen_position.y, edge_margin,
            maxf(edge_margin, viewport_size.y - edge_margin)))
    return {"position": safe_screen, "visible": true,
            "offscreen": is_offscreen}
