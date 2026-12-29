extends Node
## 音量は端末ごとに保存する。曲と効果音のバランスを変えても演出中のゲインは維持する。
const SETTINGS := "user://sera_settings.cfg"
const OUTPUT := &"SERA Mix"
const MUSIC := &"SERA BGM"
const EFFECTS := &"SERA SE"
const MAX_PERCENT := 200
const DEFAULT_PERCENT := 100
const BUSES := {"bgm": MUSIC, "se": EFFECTS}

static func percent(key: String) -> int:
    var cfg := ConfigFile.new()
    if cfg.load(SETTINGS) != OK: return DEFAULT_PERCENT
    var value: Variant = cfg.get_value("audio", key, DEFAULT_PERCENT)
    if not value is int: return DEFAULT_PERCENT
    return clampi(value, 0, MAX_PERCENT)

static func set_percent(key: String, value: int) -> bool:
    if not BUSES.has(key): return false
    var cfg := ConfigFile.new()
    var err := cfg.load(SETTINGS)
    if err != OK and err != ERR_FILE_NOT_FOUND: return false
    value = clampi(value, 0, MAX_PERCENT)
    cfg.set_value("audio", key, value)
    if cfg.save(SETTINGS) != OK: return false
    _apply(key, value)
    return true

static func _apply(key: String, value: int) -> void:
    var index := AudioServer.get_bus_index(BUSES[key])
    if index < 0: return
    if value > 0:
        AudioServer.set_bus_volume_db(index, linear_to_db(float(value) / 100.0))
    AudioServer.set_bus_mute(index, value == 0)

func _bus(bus_name: StringName, destination: StringName) -> int:
    var index := AudioServer.get_bus_index(bus_name)
    if index < 0:
        index = AudioServer.bus_count
        AudioServer.add_bus()
        AudioServer.set_bus_name(index, bus_name)
    AudioServer.set_bus_send(index, destination)
    return index

func _ready() -> void:
    # 先に送り先を作る。大きい設定で音が重なる時だけ、合計のピークを抑える。
    var output := _bus(OUTPUT, &"Master")
    if AudioServer.get_bus_effect_count(output) == 0:
        var limiter := AudioEffectHardLimiter.new()
        limiter.ceiling_db = -0.8
        limiter.release = 0.090
        AudioServer.add_bus_effect(output, limiter)
    for key in BUSES:
        _bus(BUSES[key], OUTPUT)
        _apply(key, percent(key))
    get_tree().node_added.connect(_route)

func _route(node: Node) -> void:
    if not (node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D): return
    if node.get("bus") != &"Master": return
    # 既存シーンは NexusBGM / StageBGMSector / ○○Music。OPは曲専用スクリプト。
    var label := String(node.name)
    var source := node.get_script() as Script
    var music := label.contains("BGM") or label.ends_with("Music")
    if source != null and source.resource_path.get_basename().ends_with("/phase_music"): music = true
    node.set("bus", MUSIC if music else EFFECTS)
