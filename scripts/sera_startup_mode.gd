extends Control
const OPENING_SCREENING := "res://scenes/opening/opening_screening.tscn"
const OPENING_HOST := "res://scripts/opening/sera_opening_screening.gd"
var busy: bool = false
var status: Label
var _previous_mouse_emulation: bool = false

func _ready() -> void:
    # Only the startup menu needs mouse emulation for Android GUI buttons.
    _previous_mouse_emulation = Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch = true
    var background := ColorRect.new()
    background.color = Color("#10191f")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var box := VBoxContainer.new()
    box.custom_minimum_size.x = 480
    box.add_theme_constant_override("separation",20)
    center.add_child(box)
    var title := Label.new()
    title.text = "SERA"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",56)
    box.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "SELECT MODE / 起動モード"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size",24)
    box.add_child(subtitle)
    for mode in [false,true]:
        var button := Button.new()
        button.text = "検証モード V8" if mode else "通常モード"
        button.custom_minimum_size.y = 94
        button.add_theme_font_size_override("font_size",30)
        button.pressed.connect(_choose.bind(mode))
        box.add_child(button)
        var explanation := Label.new()
        explanation.text = "専用セーブ・素材報酬・製作費を適用\nGRIDは5段階の固定構成による経済検証" if mode else "従来のプレイ・セーブデータを維持"
        explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        explanation.add_theme_font_size_override("font_size",20)
        box.add_child(explanation)
    var screening := Button.new()
    screening.text = "オープニングテスト"
    screening.custom_minimum_size.y = 94
    screening.add_theme_font_size_override("font_size", 30)
    screening.pressed.connect(_open_screening)
    box.add_child(screening)
    var caption := Label.new()
    caption.text = "最新版のムービーを試写（セーブ変更なし）"
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.add_theme_font_size_override("font_size", 20)
    box.add_child(caption)
    var training_button := Button.new()
    training_button.text = "トレーニング直通"
    training_button.custom_minimum_size.y = 94
    training_button.add_theme_font_size_override("font_size",30)
    training_button.pressed.connect(_choose.bind(false, true))
    box.add_child(training_button)
    var training_explanation := Label.new()
    training_explanation.text = "通常セーブの装備で直接トレーニングへ"
    training_explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    training_explanation.add_theme_font_size_override("font_size",20)
    box.add_child(training_explanation)
    status = Label.new()
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(status)

func _exit_tree() -> void:
    Input.emulate_mouse_from_touch = _previous_mouse_emulation

func _open_screening() -> void:
    if busy:
        return
    busy = true
    # A PackedScene can contain a node whose script failed to compile. Do
    # not replace the working menu with that otherwise empty scene.
    var host := ResourceLoader.load(OPENING_HOST, "Script") as Script
    if host == null or not host.can_instantiate():
        status.text = "オープニングテストの画面を読み込めませんでした"
        busy = false
        return
    var screening_scene := ResourceLoader.load(OPENING_SCREENING, "PackedScene") as PackedScene
    if screening_scene == null or get_tree().change_scene_to_packed(screening_scene) != OK:
        status.text = "オープニングテストを開けませんでした"
        busy = false

func _choose(validation: bool, training_direct: bool = false) -> void:
    if busy:
        return
    busy = true
    if not SeraSave.select_startup_mode(validation):
        status.text = "セーブ領域を開けませんでした"
        busy = false
        return
    var scene_path: String = "res://scenes/main.tscn" if training_direct else "res://scenes/base_exploration.tscn"
    var err: Error = get_tree().change_scene_to_file(scene_path)
    if err != OK:
        status.text = "トレーニングを開けませんでした" if training_direct else "BASEを開けませんでした"
        busy = false
