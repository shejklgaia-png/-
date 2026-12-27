extends RefCounted
## F1の腕での納刀。F1は肩3軸・肘1軸・手首で動くので、前腕の回りが肘の軸で決まる。
## 答え(sera_katana_fit.gd)どおりに左腕を置いてから、実際に置けた鞘に合わせて右手を運ぶ。座標はすべて胸の上。
const Fit = preload("res://scripts/sera_katana_fit.gd")
var noto: RefCounted
var adapter: RefCounted

func _init(owner_noto: RefCounted, arm_adapter: RefCounted) -> void:
    noto = owner_noto
    adapter = arm_adapter

func measure(body: Fit.Body, turns: Array) -> void:
    body.hinge = true
    body.upper_l = adapter.elbow_tip("L", 75.0).length()
    body.upper_r = body.upper_l
    body.lower_r = adapter._arm_links("R").z
    if body.girdle.is_empty():
        body.left -= _plug("L", Basis.IDENTITY)
        body.right -= _plug("R", Basis.IDENTITY)
    for key in body.girdle.size():
        var at: Array = body.girdle[key]
        body.girdle[key] = [at[0] - _plug("L", turns[key][0]), at[1] - _plug("R", turns[key][1])]

## 肩の受けに合う面から、肩の軸の中心までの隔たり
func _plug(side: String, turn: Basis) -> Vector3:
    return turn * adapter.MOUNT_BASIS * (adapter.plugs[side] as Node3D).position * adapter.scale_percent

func conform(stage: int, frame: float, weight: float, plan: RefCounted) -> void:
    var chest := (noto.joints["Chest"] as Node3D).global_transform.orthonormalized()
    var into := chest.affine_inverse()
    var hand: Node3D = noto.joints["Hand_R"]
    var saya: Node3D = noto.joints["Katana_l3"]
    var carry: Node3D = noto.joints["Katana_l2"]
    var now := {"turn_L": adapter.upper_turn("L").get_rotation_quaternion(), "turn_R": adapter.upper_turn("R").get_rotation_quaternion(),
        "hand": (into.basis * hand.global_basis).get_rotation_quaternion(), "carry": carry.quaternion, "saya": saya.quaternion,
        "fold_L": adapter.folds["L"], "fold_R": adapter.folds["R"], "slide": noto._slide_of(saya)}
    var parting: Dictionary = noto._parting
    if frame <= noto.FIT_OUT[0] or parting.is_empty():
        var goal := _aim(stage, minf(frame, noto.FIT_OUT[0]), plan, into)
        for key: String in goal:
            parting[key] = (now[key] as Quaternion).inverse() * (goal[key] as Quaternion) if goal[key] is Quaternion else goal[key] - now[key]
    var mixed := {}
    for key: String in now:
        mixed[key] = now[key] * Quaternion.IDENTITY.slerp(parting[key], weight) if now[key] is Quaternion else now[key] + parting[key] * weight
    adapter.steer("L", Basis(mixed["turn_L"]), mixed["fold_L"])
    carry.quaternion = (mixed["carry"] as Quaternion).normalized()
    saya.quaternion = (mixed["saya"] as Quaternion).normalized()
    saya.position = Fit.HUB + Basis(saya.quaternion) * (Vector3(mixed["slide"], 0, 0) - Fit.SEC)
    if frame > noto.FIT_OUT[0] and noto.stays_on_hilt(stage):
        # 手は柄に添えたまま、実際の鞘に付いて行く
        adapter.align_weapon_mounts()
        var g: Fit.Ghost = noto._shape(stage, frame)
        var placed := into * saya.global_transform.orthonormalized()
        var body := _body(plan, into)
        var p: Fit.Pose = noto._hold_hilt(g, placed.basis, placed * Fit.SAYA_AT, body.grip)
        var right := _right(p, g, body, into)
        adapter.steer("R", Basis(right["turn_R"]), right["fold_R"])
        adapter.steer_hand("R", chest.basis * p.hand_turn)
    else:
        adapter.steer("R", Basis(mixed["turn_R"]), mixed["fold_R"])
        adapter.steer_hand("R", chest.basis * Basis((mixed["hand"] as Quaternion).normalized()))
    adapter.align_weapon_mounts()

func shoulder(side: String) -> Vector3:
    return (adapter.shoulder_mount(side) as Transform3D).origin

## 肘の曲げはそのまま、肩から先を world の向き turn だけ回す
func lift(side: String, turn: Basis, hand: Basis) -> void:
    var mount: Basis = (adapter.shoulder_mount(side) as Transform3D).basis.orthonormalized()
    adapter.steer(side, mount.inverse() * turn * mount * adapter.upper_turn(side), adapter.folds[side])
    adapter.steer_hand(side, hand)
    adapter.align_weapon_mounts()

func _body(plan: RefCounted, into: Transform3D) -> Fit.Body:
    var body := Fit.Body.new()
    body.hinge = true
    body.left = into * adapter.shoulder_mount("L").origin
    body.right = into * adapter.shoulder_mount("R").origin
    body.upper_l = plan.body.upper_l
    body.upper_r = plan.body.upper_r
    body.lower_r = plan.body.lower_r
    body.grip = plan.body.grip
    return body

func _aim(stage: int, frame: float, plan: RefCounted, into: Transform3D) -> Dictionary:
    var g: Fit.Ghost = noto._shape(stage, frame)
    var body := _body(plan, into)
    var x := Fit.at(frame, plan.xs, plan.slopes)
    var p: Fit.Pose
    var flex := 0.0
    for again in 4:
        p = Fit.close(x, g, body)
        flex = _fold("L", (p.elbow - body.left).normalized(), -p.fore.x)
        body.upper_l = adapter.elbow_tip("L", flex).length()
    noto._eased = x[11]
    var upper := _upper("L", (p.elbow - body.left).normalized(), -p.fore.x, flex)
    # 前腕の回りは肘の軸で決まる。そのわずかな差で動いた鯉口へ、右手を合わせる
    var fore: Basis = upper * Basis(Vector3.RIGHT, deg_to_rad(-flex)) * adapter._arm_basis("L").inverse()
    var carry := fore * Basis(Vector3.UP, p.a1)
    var mouth: Vector3 = body.left + upper * adapter.elbow_tip("L", flex) + fore * Fit.MOUNT + carry * Fit.HUB \
        + p.case_turn * (Fit.SAYA_AT - Fit.SEC) + p.case_turn.x * p.slide
    p.hand += mouth - p.mouth
    var out := _right(p, g, body, into)
    out["turn_L"] = ((into * adapter.shoulder_mount("L")).basis.inverse() * upper).get_rotation_quaternion()
    out["fold_L"] = flex
    out["hand"] = p.hand_turn.get_rotation_quaternion()
    out["carry"] = Quaternion(Vector3.UP, p.a1)
    out["saya"] = (carry.transposed() * p.case_turn).get_rotation_quaternion()
    out["slide"] = p.slide
    return out

func _right(p: Fit.Pose, g: Fit.Ghost, body: Fit.Body, into: Transform3D) -> Dictionary:
    var flex := 0.0
    var way := Vector3.ZERO
    var along := Vector3.ZERO
    for again in 4:
        Fit.lead_right(p, g, body)
        way = (p.elbow_r - body.right).normalized()
        along = (p.hand - p.elbow_r).normalized()
        flex = _fold("R", way, along)
        body.upper_r = adapter.elbow_tip("R", flex).length()
    return {"turn_R": ((into * adapter.shoulder_mount("R")).basis.inverse() * _upper("R", way, along, flex)).get_rotation_quaternion(), "fold_R": flex}

## 肩から肘への向きと前腕の向きのなす角から、肘の曲げ(度)
func _fold(side: String, way: Vector3, along: Vector3) -> float:
    var wanted := way.angle_to(along)
    var low := 0.0
    var high := 144.0
    for i in 16:
        var middle := (low + high) * 0.5
        if adapter.elbow_tip(side, middle).angle_to(Vector3(0, -sin(deg_to_rad(middle)), -cos(deg_to_rad(middle)))) < wanted:
            low = middle
        else:
            high = middle
    return (low + high) * 0.5

func _upper(side: String, way: Vector3, along: Vector3, flex: float) -> Basis:
    var hinge := along.cross(way).normalized()
    var tip: Vector3 = adapter.elbow_tip(side, flex).normalized()
    return Basis(way, hinge, way.cross(hinge)) * Basis(tip, Vector3.RIGHT, tip.cross(Vector3.RIGHT)).transposed()
