extends RefCounted
## Shared portrait presentation settings; 720x1280 is design space.
const SETTINGS_PATH: String = "user://sera_settings.cfg"
const MODE_EXPANDED: String = "expanded"
const MODE_CLASSIC: String = "classic"
const REFERENCE_WIDTH: float = 720.0
const REFERENCE_HEIGHT: float = 1280.0
# Shared camera FOV for training, Bittaran combat, and NEXUS full-body view.
const COMBAT_REFERENCE_VERTICAL_FOV: float = 61.0

static func get_mode(path: String = SETTINGS_PATH) -> String:
    var settings := ConfigFile.new()
    if settings.load(path) != OK:
        return MODE_EXPANDED
    var value: Variant = settings.get_value(
        "display", "portrait_mode", MODE_EXPANDED)
    if not (value is String) or not [MODE_EXPANDED, MODE_CLASSIC].has(value):
        return MODE_EXPANDED
    return str(value)


static func set_mode(mode: String, path: String = SETTINGS_PATH) -> bool:
    if not [MODE_EXPANDED, MODE_CLASSIC].has(mode):
        return false
    var settings := ConfigFile.new()
    var result: Error = settings.load(path)
    if result != OK and result != ERR_FILE_NOT_FOUND:
        push_warning("SERA display preferences could not be loaded (%d)" % result)
        return false
    settings.set_value("display", "portrait_mode", mode)
    result = settings.save(path)
    if result != OK:
        push_warning("SERA display preferences could not be saved (%d)" % result)
        return false
    return true


static func apply(window: Window, path: String = SETTINGS_PATH) -> void:
    window.content_scale_aspect = (
        Window.CONTENT_SCALE_ASPECT_EXPAND if get_mode(path) == MODE_EXPANDED
        else Window.CONTENT_SCALE_ASPECT_KEEP)


## 720x1280 -> 1.0, 720x1680 -> 1.3125.
static func height_factor(view_size: Vector2) -> float:
    if view_size.x <= 0.0 or view_size.y <= 0.0:
        return 1.0
    return (view_size.y / view_size.x) * (
        REFERENCE_WIDTH / REFERENCE_HEIGHT)


## Keep horizontal FOV unchanged, extending only vertical FOV on tall devices.
static func vertical_fov(reference_vertical_fov: float,
        view_size: Vector2) -> float:
    return _fov_for_factor(reference_vertical_fov, height_factor(view_size))


## 戦闘の視野角。720x1280の画面での縦の角度で持ち、端末に保存する。
## 61°が標準で、その時の見え方は設定が無かった頃と同じ。機種による縦の伸びは、これまでどおり後から掛かる。
const BATTLE_FOV_DEFAULT: int = int(COMBAT_REFERENCE_VERTICAL_FOV)
const BATTLE_FOV_MIN: int = 51
const BATTLE_FOV_MAX: int = 79
const BATTLE_FOV_STEP: int = 2
static var _battle_fov: int = 0      # 0はまだ読んでいない印


static func get_battle_fov() -> int:
    if _battle_fov == 0:
        var settings := ConfigFile.new()
        var value: Variant = settings.get_value("display", "battle_fov",
            BATTLE_FOV_DEFAULT) if settings.load(SETTINGS_PATH) == OK else BATTLE_FOV_DEFAULT
        _battle_fov = clampi(value, BATTLE_FOV_MIN, BATTLE_FOV_MAX) if value is int else BATTLE_FOV_DEFAULT
    return _battle_fov


static func set_battle_fov(degrees: int) -> bool:
    var settings := ConfigFile.new()
    var result: Error = settings.load(SETTINGS_PATH)
    if result != OK and result != ERR_FILE_NOT_FOUND:
        return false
    degrees = clampi(degrees, BATTLE_FOV_MIN, BATTLE_FOV_MAX)
    settings.set_value("display", "battle_fov", degrees)
    if settings.save(SETTINGS_PATH) != OK:
        return false
    _battle_fov = degrees
    return true


## 戦闘のカメラの上下。1段で、セラが画面の高さの3%だけ上に映る。0が標準。端末に保存する。
const BATTLE_RISE_MIN: int = -4
const BATTLE_RISE_MAX: int = 5
static var _battle_rise: int = -99      # -99はまだ読んでいない印


static func get_battle_rise() -> int:
    if _battle_rise == -99:
        var settings := ConfigFile.new()
        var value: Variant = settings.get_value("display", "battle_rise", 0) if settings.load(SETTINGS_PATH) == OK else 0
        _battle_rise = clampi(value, BATTLE_RISE_MIN, BATTLE_RISE_MAX) if value is int else 0
    return _battle_rise


static func set_battle_rise(steps: int) -> bool:
    var settings := ConfigFile.new()
    var result: Error = settings.load(SETTINGS_PATH)
    if result != OK and result != ERR_FILE_NOT_FOUND:
        return false
    steps = clampi(steps, BATTLE_RISE_MIN, BATTLE_RISE_MAX)
    settings.set_value("display", "battle_rise", steps)
    if settings.save(SETTINGS_PATH) != OK:
        return false
    _battle_rise = steps
    return true


## 場面ごとに決めた角度へ、選ばれた視野角を同じ割合で効かせる。標準なら元の値のまま返す。
static func battle_fov_for(reference_vertical_fov: float) -> float:
    if get_battle_fov() == BATTLE_FOV_DEFAULT:
        return reference_vertical_fov
    return _fov_for_factor(reference_vertical_fov,
        tan(deg_to_rad(get_battle_fov()) * 0.5) / tan(deg_to_rad(BATTLE_FOV_DEFAULT) * 0.5))


static func reframe_vertical_fov(current_vertical_fov: float,
        previous_factor: float, next_factor: float) -> float:
    return _fov_for_factor(current_vertical_fov,
        next_factor / maxf(0.001, previous_factor))


static func _fov_for_factor(vertical_degrees: float, factor: float) -> float:
    var half_tan: float = tan(deg_to_rad(vertical_degrees) * 0.5)
    return clampf(rad_to_deg(2.0 * atan(half_tan * factor)), 1.0, 179.0)
