extends "res://scripts/target_parts.gd"
## 重機の、ロックできる所(小砲台・中砲台・食い込んだ頭)。場所と耐久は battle_climb.gd が持つ。
## 荷台の頭(horn face raw)の場所は、頭と顎の中でセラにいちばん近い所。どこから斬っても届く
const SIZE := {"track": Vector3(0.9, 1.5, 2.6), "sg9": Vector3(0.85, 1.5, 0.85), "head": Vector3(1.5, 1.6, 1.5), "strut": Vector3(0.8, 1.5, 0.8), "brake": Vector3(0.45, 1.5, 0.45), "sg2": Vector3(1.2, 1.5, 1.2), "horn": Vector3(2.2, 1.6, 2.2), "face": Vector3(2.2, 1.6, 2.2), "raw": Vector3(2.2, 1.6, 2.2), "warden": Vector3(1.0, 1.6, 1.0), "core": Vector3(1.9, 1.9, 1.9)}
const DEFENSE := 0.15
var d: Node
func _ready() -> void: pass      # 訓練用の的の部品は作らない
func has_part(id: String) -> bool: return d != null and d.foes.has(id)
func is_targetable(id: String) -> bool: return has_part(id) and d.foe == id
func is_intact(id: String) -> bool: return has_part(id) and d.foes[id].hp > 0.0
func get_part_aim_world(id: String) -> Vector3: return d.foes[id].aim.call() + Vector3.UP * d.world.position.y
func get_part_center(id: String) -> Vector3: return get_part_aim_world(id)
func get_part_local_aim(id: String) -> Vector3: return get_part_aim_world(id) - global_position
## The lock proxy jumps to the next objective. Bind to the machine itself.
func cut_anchor(id: String, _body: Node3D) -> Node3D:
    if id == "warden":
        return d.show.g as Node3D
    var key: String = {"track": "track_L0", "sg9": "sg_9", "sg2": "sg_2", "brake": "crane_hook",
        "horn": "jaw", "face": "jaw", "raw": "jaw", "core": "kcore"}.get(id, id)
    return d.boss.parts.get(key, d.boss) as Node3D

## 刃が届く高さに合わせ、足元の面から上へ取る
func get_part_aabb(id: String) -> AABB:
    var h: Vector3 = SIZE[id]; var p := get_part_aim_world(id); return AABB(Vector3(p.x - h.x, 0.1, p.z - h.z), Vector3(h.x * 2.0, h.y * 2.0, h.z * 2.0))
func get_visible_part_ids(_o: Vector3, _b: AABB) -> Array[String]:
    var o: Array[String] = []; if d != null and d.foe != "": o.append(d.foe)
    return o
func select_camera_front_part(_v: Camera3D, _c: String) -> String: return d.foe if d != null else ""
func select_actor_parallel_lines_part(_o: Vector3, _c: Vector3) -> String: return d.foe if d != null else ""
func get_part_defense(_id: String) -> float: return DEFENSE
func get_part_name(id: String) -> String: return d.foes[id].name if has_part(id) else "BODY"
func get_part_integrity(id: String) -> float: return d.foes[id].hp * d.durability[id] if has_part(id) else 0.0
func get_part_max_integrity(id: String) -> float: return d.durability.get(id, 1.0)
func status_line() -> String: return ""
func apply_part_hit(id: String, raw_attack: float, _raw_break: float) -> Dictionary:
    var n := maxi(1, roundi(raw_attack * (1.0 - DEFENSE))); var gone: bool = d.hit(id, raw_attack)
    return {"part": id, "body_damage": n, "part_damage": raw_attack, "broken": gone, "kind": "", "broken_legs": 0}
func trigger_part_hit_fx(id: String, _sec: float) -> void: d.flash(id)
func advance_part_hit_fx(_dt: float) -> void: pass
func reset_parts() -> void: pass
