extends RefCounted
## ビットタランの砲の基部。胴の上の旋回台、砲を左右から挟む3段伸縮の柱、砲の耳軸をつなぐ。
## 砲(Dorsal)の姿勢が決まった後に呼ぶ。柱は、付け根から耳軸まで、いつも実際の長さと向きで届く。
## 部品が1つでも無い機体では何もしない。
const MOTOR := Vector3(0.0, 1.0822, 0.0)
## 耳軸までの左右の幅と、縮んだ時の柱の長さ(モデルのm)
const HALF := 0.60
const REST := 0.9622
const STAGES := {"ColumnA_": 1.0 / 3.0, "ColumnB_": 2.0 / 3.0, "ColumnTop_": 1.0}
var _body: Node3D
var _gun: Node3D
var _table: Node3D
var _columns: Array[Dictionary] = []
var _size := 1.0


## size: モデルの倍率(2倍で焼いた機体は2)
func setup(body: Node3D, gun: Node3D, size: float = 1.0) -> bool:
    _body = body
    _gun = gun
    _size = size
    _table = body.get_node_or_null("Turret") as Node3D
    if _table == null:
        return false
    _table.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    for side in [-1.0, 1.0]:
        var tag := "L" if side < 0.0 else "R"
        var foot := _table.get_node_or_null("Column_" + tag) as Node3D
        if foot == null:
            return false
        foot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
        var column := {"side": side, "foot": foot, "stages": []}
        for stage: String in STAGES:
            var tube := foot.get_node_or_null(stage + tag) as Node3D
            if tube == null:
                return false
            tube.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
            column.stages.append([tube, STAGES[stage], REST * size if stage == "ColumnTop_" else 0.0])
        _columns.append(column)
    return true


func ready() -> bool:
    return _columns.size() == 2


func solve() -> void:
    if not ready():
        return
    # 胴から見た砲。台は胴の上の輪に乗ったまま、砲の左右の軸に合わせて回る。
    var gun := _body.global_transform.affine_inverse() * _gun.global_transform
    var across := gun.basis.x.normalized()
    var ahead := across.cross(Vector3.UP).normalized()
    _table.basis = Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead)
    var pivot := gun * (MOTOR * _size)
    var back := _table.transform.affine_inverse()
    var axis := back.basis * across
    for column in _columns:
        var foot: Node3D = column.foot
        var way: Vector3 = back * (pivot + across * (float(column.side) * HALF * _size)) - foot.position
        var far := way.length()
        var up := way / far
        var face := axis.cross(up).normalized()
        foot.basis = Basis(up.cross(face), up, face)
        for stage: Array in column.stages:
            (stage[0] as Node3D).position = Vector3.UP * (float(stage[2]) + (far - REST * _size) * float(stage[1]))
