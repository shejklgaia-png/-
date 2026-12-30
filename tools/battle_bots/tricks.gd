extends RefCounted
## 裏をかく役の動き。run.py の --trick 名前 で使う。decide が true を返したコマは、ふだんの考えを飛ばす。false なら腕前どおりに戦う。
## 指でできる事だけを使う: p.run(向き) p.still() p.step(向き) p.tap() p.guard(秒)。向きは世界の Vector3(p.way_of("out"/"in"/"left"/"right", out) も使える)。
## 見てよい物: p.me() p.boss() p.gap()(表面までの距離) view.threat()(来ている技) view.opening()(隙の残り秒) world.target.global_transform。技の表の中身を先読みしない。
var world: Node
var view: RefCounted
var name := ""
var clock := 0.0
var next_tap := 0.0

func setup(w: Node, v: RefCounted, n: String) -> void:
    world = w; view = v; name = n

func decide(p: RefCounted, dt: float) -> bool:
    clock += dt
    var out: Vector3 = (p.me() - p.boss()).normalized()
    match name:
        "密着": # いつも体の下に居て斬り続ける。危ない時だけ腕前どおりに避ける
            if not view.threat().is_empty(): return false
            if p.gap() > 0.6: p.run(-out)
            _tap(p, 0.2); return true
    return false

func _tap(p: RefCounted, every: float) -> void:
    if clock >= next_tap: next_tap = clock + every; p.tap()
