extends RefCounted
## 当たる瞬間に、当てる腕を伸ばし切る。「ヒットフレームの攻撃は伸びきっている必要があり」(本人の決まり)
## 肩から手首への向きと、手と武器の向きは変えずに、手首だけを先へ送って肘を伸ばす。
## 姿勢がすべて決まった後、腕の向きの上限(sera_arm_limits.gd)の直前に足す。次のコマの計算の前に、二重関節の処理が元へ戻す。

const BEND := deg_to_rad(8.0) # 伸ばした時に残す肘の曲がり
## 技: [当てる腕, 伸ばし始め, 伸び切り, 伸ばし終わり, 元の動きへ戻る(秒), 一緒に送る手]
const CLIPS := {
    "Hammer_01": ["R", 0.15, 0.25, 0.30, 0.50, "L"], "Hammer_02": ["R", 0.22, 0.333, 0.39, 0.60, "L"], "Hammer_03": ["R", 0.57, 0.683, 0.76, 0.98, "L"],
    "Claw_0_KILN_2": ["L", 0.20, 0.317, 0.367, 0.50, ""],
}
## ほかの武器も同じ名前の技を使う物は、武器の種類で分ける
const HELD := {
    "CLAW": {"Claw_01": ["R", 0.08, 0.15, 0.20, 0.32, ""], "Claw_02": ["L", 0.08, 0.15, 0.20, 0.32, ""], "Claw_03": ["RL", 0.23, 0.333, 0.40, 0.52, ""]},
    "LANCE": {"melee1": ["R", 0.09, 0.165, 0.22, 0.36, ""], "Melee2": ["R", 0.09, 0.165, 0.22, 0.36, ""], "Melee3": ["R", 0.26, 0.35, 0.50, 0.68, ""]},
    "KATANA": {"Melee_katana2": ["R", 0.05, 0.15, 0.32, 0.45, ""]},
}
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")

## ハンマーで右腕を伸ばすと、送った左の肘が胸へ3〜6cm深く入る機体。直すまで、元の動きのまま
const FOLDED := ["HKG", "MAR", "RBG", "RIN", "SWF"]
const FALL := 9.0 # 技が切り替わった時に、残った伸びを戻す速さ(1秒あたり)

var _now := {}
var _mates := {}
var _clock := 0

func apply(clip: String, time: float, nodes: Dictionary, source: Dictionary, weapon: String, arms: String) -> void:
    var ticks := Time.get_ticks_usec()
    var span := minf((ticks - _clock) * 0.000001, 0.1)
    _clock = ticks
    var spec: Array = CLIPS.get(clip, (HELD.get("LANCE" if weapon in HandRules.LANCES else HandRules.weapon_class(weapon), {}) as Dictionary).get(clip, []))
    if spec.is_empty() and _now.is_empty():
        return
    if arms in FOLDED and weapon in HandRules.HAMMERS:
        spec = []
    var goal := 0.0
    if not spec.is_empty():
        goal = smoothstep(spec[1], spec[2], time) * (1.0 - smoothstep(spec[3], spec[4], time))
    for side: String in ["R", "L"]:
        var mine: float = goal if not spec.is_empty() and String(spec[0]).contains(side) else 0.0
        var amount := maxf(mine, float(_now.get(side, 0.0)) - FALL * span)
        if amount <= 0.0:
            _now.erase(side)
            continue
        _now[side] = amount
        if mine > 0.0:
            _mates[side] = String(spec[5])
        var hand: Node3D = nodes["Hand_" + side]
        var way := hand.global_position - (nodes["UpperArm_" + side] as Node3D).global_position
        var short: float = (nodes["Forearm_" + side] as Node3D).position.length()
        var long: float = hand.position.length()
        var step := way.normalized() * maxf(sqrt(short * short + long * long + 2.0 * short * long * cos(BEND)) - way.length(), 0.0) * amount
        var mate := String(_mates.get(side, ""))
        if mate != "": # 一緒に柄を持つ手が届く所まで
            step *= _share(nodes, mate, step)
        if step.length() < 0.0005:
            continue
        _send(nodes, source, side, step)
        if mate != "":
            _send(nodes, source, mate, step)

## 手首を step の何割まで送れるか
static func _share(nodes: Dictionary, side: String, step: Vector3) -> float:
    var line := (nodes["Hand_" + side] as Node3D).global_position - (nodes["UpperArm_" + side] as Node3D).global_position
    var most: float = maxf(((nodes["Forearm_" + side] as Node3D).position.length() + (nodes["Hand_" + side] as Node3D).position.length()) * 0.998, line.length())
    # 直線と球の交わり
    var a := step.length_squared()
    var b := line.dot(step)
    if a < 1e-9:
        return 1.0
    return clampf((-b + sqrt(maxf(b * b - a * (line.length_squared() - most * most), 0.0))) / a, 0.0, 1.0)

## 手首を step だけ送り、肘を元の側へ曲げたまま上腕と前腕を合わせる。手の向きは変えない
static func _send(nodes: Dictionary, source: Dictionary, side: String, step: Vector3) -> void:
    var upper: Node3D = nodes["UpperArm_" + side]
    var fore: Node3D = nodes["Forearm_" + side]
    var hand: Node3D = nodes["Hand_" + side]
    for node: Node3D in [upper, fore, hand]:
        if not source.has(node):
            source[node] = node.transform
    var root := upper.global_position
    var elbow := fore.global_position
    var wrist := hand.global_position
    var short := root.distance_to(elbow)
    var long := elbow.distance_to(wrist)
    var line := wrist + step - root
    var far := clampf(line.length(), absf(short - long) + 0.001, short + long - 0.0005)
    var way := line.normalized()
    var pole := (elbow - root).slide(way)
    if pole.length_squared() < 1e-10:
        return
    var deep := (far * far + short * short - long * long) / (2.0 * far)
    var joint := root + way * deep + pole.normalized() * sqrt(maxf(short * short - deep * deep, 0.0))
    var held := hand.global_basis
    var arm := Basis(Quaternion((elbow - root).normalized(), (joint - root).normalized())) * upper.global_basis
    var bone := Basis(Quaternion((wrist - elbow).normalized(), (root + way * far - joint).normalized())) * fore.global_basis
    upper.global_basis = arm
    fore.global_basis = bone
    hand.global_basis = held
