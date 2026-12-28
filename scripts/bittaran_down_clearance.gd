extends RefCounted
## Bittaran-only, planar, deterministic clearance for a falling BODY.
## The arena floor is visual; never resolve a torso overlap by pushing SERA
## vertically through Y=0. Prefer an open nearest side, then skirt a shin.
const CLEARANCE: float = 0.08

static func _point_xz(point: Vector3) -> Vector2:
    return Vector2(point.x, point.z)

static func _box_xz(box: AABB, radius: float) -> Rect2:
    return Rect2(Vector2(box.position.x - radius, box.position.z - radius),
        Vector2(box.size.x + radius * 2.0, box.size.z + radius * 2.0))

static func _hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
    # Exact 2D slab intersection (unlike endpoint-only tests, this also
    # catches a thin foot that lies halfway along a movement sweep).
    var low: Vector2 = rect.position
    var high: Vector2 = rect.end
    var d: Vector2 = b - a
    var enter: float = 0.0
    var leave: float = 1.0
    for axis in range(2):
        var origin: float = a.x if axis == 0 else a.y
        var v: float = d.x if axis == 0 else d.y
        var mn: float = low.x if axis == 0 else low.y
        var mx: float = high.x if axis == 0 else high.y
        if absf(v) < 0.00001:
            if origin < mn or origin > mx:
                return false
        else:
            var t1: float = (mn - origin) / v
            var t2: float = (mx - origin) / v
            if t1 > t2:
                var tmp: float = t1
                t1 = t2
                t2 = tmp
            enter = maxf(enter, t1)
            leave = minf(leave, t2)
            if enter > leave:
                return false
    return true

static func _first_obstacle(from_pos: Vector2, destination: Vector2,
        feet: Array[AABB], radius: float) -> int:
    for i in range(feet.size()):
        if _hits_rect(from_pos, destination, _box_xz(feet[i], radius)):
            return i
    return -1

static func _escape_choices(position: Vector2, body: Rect2,
        forward: Vector2) -> Array[Vector2]:
    # Four shortest axis-aligned exits from the real BODY mesh footprint.
    # The tie-breaker is the boss's forward direction, never a random side.
    var distance: float = 0.05
    var result: Array[Vector2] = [
        Vector2(body.position.x - distance, position.y),
        Vector2(body.end.x + distance, position.y),
        Vector2(position.x, body.position.y - distance),
        Vector2(position.x, body.end.y + distance)
    ]
    result.sort_custom(func(a: Vector2, b: Vector2) -> bool:
        var ca: float = a.distance_to(position)
        var cb: float = b.distance_to(position)
        if absf(ca - cb) < 0.01:
            return (a - position).dot(forward) > (b - position).dot(forward)
        return ca < cb)
    return result

static func escape_waypoint(player_world: Vector3, body_box: AABB,
        foot_boxes: Array[AABB], actor_radius: float,
        boss_forward: Vector3) -> Dictionary:
    var margin: float = actor_radius + CLEARANCE
    var body: Rect2 = _box_xz(body_box, margin)
    var p: Vector2 = _point_xz(player_world)
    var inside: bool = body.has_point(p)
    var touching_foot: bool = false
    for foot in foot_boxes:
        if _box_xz(foot, margin).has_point(p):
            touching_foot = true
    if not inside and not touching_foot:
        return {"active": false, "waypoint": player_world, "foot_detour": false}
    var forward: Vector2 = Vector2(boss_forward.x, boss_forward.z).normalized()
    if forward.length_squared() < 0.001:
        forward = Vector2.UP

    # If already touching a foot, exit toward its NEAREST horizontal side.
    # Never choose a vertical collision response or push the player under it.
    if touching_foot:
        var best: Vector2 = p
        var best_cost: float = INF
        for foot in foot_boxes:
            var rect: Rect2 = _box_xz(foot, margin)
            if not rect.has_point(p):
                continue
            for v in [
                Vector2(rect.position.x - CLEARANCE, p.y),
                Vector2(rect.end.x + CLEARANCE, p.y),
                Vector2(p.x, rect.position.y - CLEARANCE),
                Vector2(p.x, rect.end.y + CLEARANCE)]:
                var cost: float = p.distance_to(v)
                if body.has_point(v):
                    cost += 1.0
                if cost < best_cost:
                    best = v
                    best_cost = cost
        return {"active": true, "waypoint": Vector3(best.x,
            player_world.y, best.y), "foot_detour": true}

    # Select an exit that does not intersect any enlarged shin collider.
    # If the nearest door is occupied by a leg, route around its side instead.
    var options: Array[Vector2] = _escape_choices(p, body, forward)
    for choice in options:
        if _first_obstacle(p, choice, foot_boxes, margin) == -1:
            return {"active": true, "waypoint": Vector3(choice.x,
                player_world.y, choice.y), "foot_detour": false}
    # All four exits blocked: take the nearest leg's horizontal flank.
    var first: int = _first_obstacle(p, options[0], foot_boxes, margin)
    if first >= 0:
        var obstacle: Rect2 = _box_xz(foot_boxes[first], margin)
        var flank: Array[Vector2] = [
            Vector2(obstacle.position.x - CLEARANCE, p.y),
            Vector2(obstacle.end.x + CLEARANCE, p.y),
            Vector2(p.x, obstacle.position.y - CLEARANCE),
            Vector2(p.x, obstacle.end.y + CLEARANCE)]
        flank.sort_custom(func(a: Vector2, b: Vector2) -> bool:
            return p.distance_to(a) < p.distance_to(b))
        return {"active": true, "waypoint": Vector3(flank[0].x,
            player_world.y, flank[0].y), "foot_detour": true}
    return {"active": true, "waypoint": Vector3(options[0].x,
        player_world.y, options[0].y), "foot_detour": false}

static func safe_advance(start: Vector3, wanted: Vector3,
        foot_boxes: Array[AABB], actor_radius: float) -> Vector3:
    var margin: float = actor_radius + CLEARANCE
    var a: Vector2 = _point_xz(start)
    var b: Vector2 = _point_xz(wanted)
    var obstacle: int = _first_obstacle(a, b, foot_boxes, margin)
    if obstacle < 0:
        return wanted
    var rect: Rect2 = _box_xz(foot_boxes[obstacle], margin)
    if rect.has_point(a):
        # Depenetration route supplied by escape_waypoint() may leave a foot.
        return wanted
    var motion: Vector2 = b - a
    if motion.length_squared() < 0.00001:
        return start
    var normal: Vector2 = Vector2(-motion.y, motion.x).normalized()
    var foot_mid: Vector2 = rect.get_center()
    var side: float = signf((a - foot_mid).dot(normal))
    if absf(side) < 0.01:
        side = 1.0
    var tangent: Vector2 = normal * side
    var candidate: Vector2 = a + tangent * motion.length()
    if _first_obstacle(a, candidate, foot_boxes, margin) >= 0:
        candidate = a - tangent * motion.length()
    if _first_obstacle(a, candidate, foot_boxes, margin) >= 0:
        return start
    return Vector3(candidate.x, wanted.y, candidate.y)


## 倒れた頭へ斬りかかる道順。頭から ring だけ離れた、刃の届く所まで、
## 脚と車体の角を伝う一番短い道を選び、その最初の曲がり角を返す。
const APPROACH_SPOTS := 16
## 頭の後ろ側は車体が邪魔なので、少し遠回りでも前へ出る。
const BEHIND_COST := 3.0

static func approach_waypoint(player_world: Vector3, head: Vector3, boxes: Array[AABB],
        actor_radius: float, ring: float, front: Vector3) -> Vector3:
    var spots: Array[Vector2] = []
    var extra: Array[float] = []
    for i in APPROACH_SPOTS:
        var spot: Vector2 = _point_xz(head) + Vector2.from_angle(TAU * i / APPROACH_SPOTS) * ring
        spots.append(spot)
        extra.append(BEHIND_COST if (spot - _point_xz(head)).dot(_point_xz(front)) < 0.0 else 0.0)
    return _first_corner(player_world, head, boxes, actor_radius, spots, extra)


## 倒れた胴体へ斬りかかる道順。胴体の箱から ring だけ離れた所のうち、脚をよけて一番早く着く所へ向かう。
static func hull_waypoint(player_world: Vector3, hull: AABB, boxes: Array[AABB],
        actor_radius: float, ring: float) -> Vector3:
    var from: Vector2 = _point_xz(player_world)
    var rect := Rect2(hull.position.x, hull.position.z, hull.size.x, hull.size.z)
    var near: Vector2 = from.clamp(rect.position, rect.end)
    var spots: Array[Vector2] = [near + (from - near).limit_length(ring)]
    for i in APPROACH_SPOTS:
        var way := Vector2.from_angle(TAU * i / APPROACH_SPOTS)
        # 箱のふちを1周する。角も、辺の途中も、箱からの距離は ring。
        var edge: Vector2 = (rect.get_center() + way * rect.size.length()).clamp(rect.position, rect.end)
        spots.append(edge + way * ring)
    var extra: Array[float] = []
    extra.resize(spots.size())
    extra.fill(0.0)
    return _first_corner(player_world, hull.get_center(), boxes, actor_radius, spots, extra)


## 箱の角を伝って spots のどれかへ着く一番短い道の、最初の曲がり角。道がなければ goal。
static func _first_corner(player_world: Vector3, goal: Vector3, boxes: Array[AABB],
        actor_radius: float, spots: Array[Vector2], extra: Array[float]) -> Vector3:
    var from: Vector2 = _point_xz(player_world)
    var solid: Array[Rect2] = []
    var points: Array[Vector2] = [from]
    for box in boxes:
        # 今いる所を含む箱は、出ていく途中なので、壁とみなさない。
        var rect: Rect2 = _box_xz(box, actor_radius)
        if not rect.has_point(from):
            solid.append(rect)
        var around: Rect2 = rect.grow(CLEARANCE)
        points.append_array([around.position, around.end,
            Vector2(around.position.x, around.end.y), Vector2(around.end.x, around.position.y)])
    var first_spot: int = points.size()
    points.append_array(spots)
    var cost: Array[float] = []
    var back: Array[int] = []
    var open: Array[bool] = []
    for i in points.size():
        cost.append(INF)
        back.append(0)
        open.append(i == 0 or not solid.any(func(rect: Rect2) -> bool: return rect.has_point(points[i])))
    cost[0] = 0.0
    for _step in points.size():
        var at: int = -1
        for i in points.size():
            if open[i] and cost[i] < INF and (at < 0 or cost[i] < cost[at]):
                at = i
        if at < 0:
            break
        if at >= first_spot:
            while back[at] != 0:
                at = back[at]
            return Vector3(points[at].x, goal.y, points[at].y)
        open[at] = false
        for i in points.size():
            if not open[i]:
                continue
            var next: float = cost[at] + points[at].distance_to(points[i])
            if i >= first_spot:
                next += extra[i - first_spot]
            if next < cost[i] and not solid.any(func(rect: Rect2) -> bool:
                    return _hits_rect(points[at], points[i], rect)):
                cost[i] = next
                back[i] = at
    return goal
