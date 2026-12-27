extends Node3D
## 砲の溜めの玉と、照射の光の筋。白い芯、色の付いた外側、周りを走る細い筋。床に着いた所で止まる。
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const REACH := 40.0
const RINGS := 7
const TINTS := {"amber": Color(1.0, 0.55, 0.16, 0.55), "green": Color(0.42, 1.0, 0.50, 0.50), "cyan": Color(0.30, 0.80, 1.0, 0.50)}
const SOUNDS := {"charge": ["res://assets/bittaran_charge_v480.ogg", -10.0], "attack": ["res://assets/bittaran_laser_attack_v480.ogg", -8.0],
    "loop": ["res://assets/bittaran_laser_sustain_loop_v480.ogg", -11.0]}
const SCORCH_EVERY := 0.09
var _radius := 0.3
var _tube := Node3D.new()
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _ball := Node3D.new()
var _bands: Array[MeshInstance3D] = []
var _motes: Array[MeshInstance3D] = []
var _voices := {}
var _clock := 0.0
var _strength := 0.0
var _long := REACH
var _burn := 0.0
var _on := ""


func _init(radius: float, tint: String) -> void:
    name = "TaranBeam"
    top_level = true
    _radius = radius
    var hue: Color = TINTS[tint]
    _halo = _pipe(radius, hue)
    _core = _pipe(radius * 0.52, Shots.CORE)
    _tube.add_child(_halo)
    _tube.add_child(_core)
    for i in RINGS:
        # 筒に沿って前へ流れる、濃い色の輪
        var band := _pipe(radius * 1.22, Color(hue, 0.42))
        _bands.append(band)
        _tube.add_child(band)
    add_child(_tube)
    _ball.add_child(_globe(1.0, hue))
    _ball.add_child(_globe(0.58, Shots.CORE))
    add_child(_ball)
    for i in 8:
        var mote := _globe(0.10, hue)
        _motes.append(mote)
        add_child(mote)
    hide()


func _ready() -> void:
    for key: String in SOUNDS:
        var sound := ResourceLoader.load(SOUNDS[key][0], "AudioStream") as AudioStream if ResourceLoader.exists(SOUNDS[key][0], "AudioStream") else null
        if sound == null:
            continue
        var voice := AudioStreamPlayer.new()
        voice.stream = sound
        voice.volume_db = SOUNDS[key][1]
        add_child(voice)
        _voices[key] = voice


static func _pipe(radius: float, tint: Color) -> MeshInstance3D:
    var shape := CylinderMesh.new()
    shape.top_radius = radius
    shape.bottom_radius = radius
    shape.height = 1.0
    shape.radial_segments = 14
    shape.rings = 1
    return _solid(shape, tint)


static func _globe(radius: float, tint: Color) -> MeshInstance3D:
    var shape := SphereMesh.new()
    shape.radius = radius
    shape.height = radius * 2.0
    shape.radial_segments = 14
    shape.rings = 7
    return _solid(shape, tint)


static func _solid(shape: PrimitiveMesh, tint: Color) -> MeshInstance3D:
    shape.material = Shots.light(tint, tint == Shots.CORE)
    var node := MeshInstance3D.new()
    node.mesh = shape
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func _say(key: String) -> void:
    if _on == key:
        return
    _on = key
    for name_: String in _voices:
        if name_ != key and not (key == "loop" and name_ == "attack"):
            _voices[name_].stop()
    if key == "loop" and _voices.has("attack"):
        _voices["attack"].play()
    if _voices.has(key):
        _voices[key].play()


## 溜め。周りの粒が砲口へ集まり、玉が育つ。撃つ直前に少し縮む。
func gather(at: Vector3, way: Vector3, share: float, dt: float) -> void:
    _say("charge")
    show()
    _tube.hide()
    _ball.show()
    _clock += dt
    var size := _radius * (0.25 + 1.75 * smoothstep(0.0, 0.8, share)) * (1.0 - 0.45 * smoothstep(0.86, 1.0, share))
    _ball.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size * (1.0 + 0.06 * sin(_clock * 43.0))), at + way * _radius)
    var side := way.cross(Vector3.UP).normalized()
    var rise := side.cross(way)
    for i in _motes.size():
        var u := fposmod(_clock * 1.5 + i * 0.618, 1.0)
        var turn := i * 2.4 + _clock * 1.7
        var out := (side * cos(turn) + rise * sin(turn)) * (1.0 - u) * _radius * 6.0 + way * (1.0 - u) * _radius * 3.0
        _motes[i].visible = share < 0.9
        _motes[i].global_position = at + way * _radius + out
        _motes[i].scale = Vector3.ONE * lerpf(0.4, 1.0, u)


## 照射。届いた長さ(床か40m先まで)を返す。
func fire(at: Vector3, way: Vector3, dt: float) -> float:
    _say("loop")
    show()
    _clock += dt
    _strength = minf(1.0, _strength + dt / 0.07)
    _long = REACH
    if way.y < -0.001:
        _long = minf(REACH, at.y / -way.y)
    for mote in _motes:
        mote.hide()
    _place(at, way)
    return _long


func _place(at: Vector3, way: Vector3) -> void:
    _tube.show()
    _ball.show()
    var side := way.cross(Vector3.UP).normalized()
    _tube.global_transform = Transform3D(Basis(side, way, side.cross(way)), at)
    var wide := _strength * (1.0 + 0.07 * sin(_clock * 61.0))
    for pipe in [_core, _halo]:
        pipe.scale = Vector3(wide, _long, wide)
        pipe.position.y = _long * 0.5
    for i in _bands.size():
        var along := fposmod(_clock * 34.0 + i * _long / RINGS, _long)
        var span := minf(1.5, _long - along)
        _bands[i].scale = Vector3(wide, maxf(0.01, span), wide)
        _bands[i].position.y = along + span * 0.5
    _ball.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * _radius * 1.7 * wide), at + way * _radius * 0.4)


## 床に当たっている所の土ぼこりを出す頃か。
func scorch(dt: float) -> bool:
    _burn -= dt
    if _burn > 0.0 or _long >= REACH:
        return false
    _burn = SCORCH_EVERY
    return true


## 撃ち終わり。その場で細くなって消える。
func fade(dt: float) -> void:
    if not visible:
        return
    if _on != "":
        _say("")
    _strength -= dt / 0.16
    if _strength <= 0.0:
        stop()
        return
    for pipe in [_core, _halo] + _bands:
        pipe.scale.x = _strength
        pipe.scale.z = _strength
    _ball.scale = Vector3.ONE * _radius * 1.7 * _strength


func stop() -> void:
    _strength = 0.0
    _on = ""
    for key: String in _voices:
        _voices[key].stop()
    hide()
