extends Node
## ビットタランの目の絞りとピント環、砲口の加速の輪を動かす。見た目だけ。技の段階を読んで材質へ値を書く。
## ふだんは半開き → 狙う間は絞り込む → 打つ瞬間に全開。倒れると、細く閉じたまま止まる。
const OPEN := 0.62
const AIM := 0.34
const LOCK := 0.06
const WIDE := 1.0
const SPEED := 13.0      # 1秒に近づく割合

var _battle: Node3D
var _skin: RefCounted
var _eye: ShaderMaterial
var _gun: Array[ShaderMaterial] = []      # 砲の架台と、砲身
var _iris := OPEN
var _focus := 0.0
var _charge := 0.0
var _clock := 0.0


static func run(battle: Node3D, skin: RefCounted) -> void:
    var own: Node = new()
    own.name = "WorksOptics"
    own._battle = battle
    own._skin = skin
    own._eye = skin.call("_paint", "head/eye")
    own._gun.assign([skin.call("_paint", "gun"), skin.call("_paint", "gun/barrel")])
    own.process_priority = 95
    battle.add_child(own)


func _process(delta: float) -> void:
    _clock += delta
    var power: float = _skin.get("_power")
    var railgun: Node3D = _battle.get("bittaran_railgun")
    var ball := railgun.get("muzzle_flash") as MeshInstance3D if railgun != null else null
    var loading := clampf(ball.scale.x, 0.0, 1.0) if ball != null and ball.visible else 0.0
    var want := OPEN + 0.05 * sin(_clock * 1.7)
    if power < 0.9:
        want = LOCK * power
    elif loading > 0.0:
        want = lerpf(AIM, LOCK, loading)
    else:
        var frame: Dictionary = _battle.get("bittaran_attack_frame")
        var phase := str(frame.get("phase", ""))
        if not frame.is_empty() and phase != "recovery":
            if phase == "strike" or bool(frame.get("hit_window", false)):
                want = WIDE
            elif phase == "hold" or str(frame.get("presentation_aim_state", "")) == "fixed":
                want = LOCK
            else:
                want = AIM
    var near := 1.0 - exp(-SPEED * delta)
    var iris := lerpf(_iris, want, near)
    if absf(iris - _iris) > 0.0004:
        _iris = iris
        _eye.set_shader_parameter("iris", _iris)
    var focus := lerpf(_focus, (1.0 - want) * 1.9, near * 0.7)
    if absf(focus - _focus) > 0.0006:
        _focus = focus
        _eye.set_shader_parameter("focus", _focus)
    var charge := lerpf(_charge, loading, near)
    if absf(charge - _charge) > 0.002:
        _charge = charge
        for paint in _gun:
            paint.set_shader_parameter("charge", _charge)
