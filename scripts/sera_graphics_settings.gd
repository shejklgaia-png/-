extends RefCounted
## Device-wide graphics switches; no save-slot or gameplay-state mutations.
const SETTINGS_PATH: String = "user://sera_settings.cfg"
const CEL_STRENGTH_LEVELS: Array[int] = [0, 25, 50, 75, 100]
const DEFAULT_CEL_STRENGTH: int = 100
## Percent of the window’s actual game surface; 100 is MAX.
const RESOLUTION_LEVELS: Array[int] = [100, 75, 50, 25]
const DEFAULT_RESOLUTION_PERCENT: int = 100
const OPTIONS: Dictionary = {
    "base_outline": true,
    "character_outline": true,
    "part_outline": true,
    "motion_blur": true,
    "battle_lighting": true,
    "adaptive_3d_resolution": false,
    "freeze_base_background": false,
    "compact_ui_atlas": false,
    "dev_stats": false,
}

static func get_enabled(key: String, path: String = SETTINGS_PATH) -> bool:
    var default_value: bool = bool(OPTIONS.get(key, true))
    if not OPTIONS.has(key):
        return default_value
    var settings := ConfigFile.new()
    if settings.load(path) != OK:
        return default_value
    var value: Variant = settings.get_value("graphics", key, default_value)
    return bool(value) if value is bool else default_value


static func set_enabled(key: String, enabled: bool,
        path: String = SETTINGS_PATH) -> bool:
    if not OPTIONS.has(key):
        return false
    var settings := ConfigFile.new()
    var error: Error = settings.load(path)
    if error != OK and error != ERR_FILE_NOT_FOUND:
        push_warning("SERA graphics preferences load failed (%d)" % error)
        return false
    settings.set_value("graphics", key, enabled)
    error = settings.save(path)
    if error != OK:
        push_warning("SERA graphics preferences save failed (%d)" % error)
        return false
    return true


## Integer percentage, with a backwards-compatible default for existing devices.
static func get_cel_strength(path: String = SETTINGS_PATH) -> int:
    var settings := ConfigFile.new()
    if settings.load(path) != OK:
        return DEFAULT_CEL_STRENGTH
    var stored: Variant = settings.get_value("graphics", "cel_strength", DEFAULT_CEL_STRENGTH)
    if not (stored is int) or not CEL_STRENGTH_LEVELS.has(stored):
        return DEFAULT_CEL_STRENGTH
    return int(stored)


static func apply_cel_strength(percent: int) -> void:
    if CEL_STRENGTH_LEVELS.has(percent):
        RenderingServer.global_shader_parameter_set("sera_cel_strength", float(percent) / 100.0)


static func set_cel_strength(percent: int, path: String = SETTINGS_PATH) -> bool:
    if not CEL_STRENGTH_LEVELS.has(percent):
        return false
    var settings := ConfigFile.new()
    var error: Error = settings.load(path)
    if error != OK and error != ERR_FILE_NOT_FOUND:
        push_warning("SERA graphics preferences load failed (%d)" % error)
        return false
    settings.set_value("graphics", "cel_strength", percent)
    error = settings.save(path)
    if error != OK:
        push_warning("SERA graphics preferences save failed (%d)" % error)
        return false
    apply_cel_strength(percent)
    return true


static func get_resolution_percent(path: String = SETTINGS_PATH) -> int:
    var settings := ConfigFile.new()
    if settings.load(path) != OK:
        return DEFAULT_RESOLUTION_PERCENT
    var value: Variant = settings.get_value("graphics", "resolution_percent", DEFAULT_RESOLUTION_PERCENT)
    if value is int and value == 60:
        # The retired 60% preset migrates to the nearest supported option.
        return 50
    return int(value) if value is int and RESOLUTION_LEVELS.has(value) else DEFAULT_RESOLUTION_PERCENT


static func set_resolution_percent(percent: int, path: String = SETTINGS_PATH) -> bool:
    if not RESOLUTION_LEVELS.has(percent):
        return false
    var settings := ConfigFile.new()
    var error: Error = settings.load(path)
    if error != OK and error != ERR_FILE_NOT_FOUND:
        push_warning("SERA graphics preferences load failed (%d)" % error)
        return false
    settings.set_value("graphics", "resolution_percent", percent)
    error = settings.save(path)
    if error != OK:
        push_warning("SERA graphics preferences save failed (%d)" % error)
    return error == OK
