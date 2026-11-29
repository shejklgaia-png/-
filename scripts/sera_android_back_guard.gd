extends Node
## Android system Back must not exit or navigate within gameplay.
func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().set_quit_on_go_back(false)
    if not OS.has_feature("android"):
        set_process_input(false)
        return
    # Keep in-game touch buttons and controller cancel mappings.
    # Do not let a legacy Android Escape mapping become UI cancel.
    for event in InputMap.action_get_events("ui_cancel"):
        if event is InputEventKey and _is_back_key(event):
            InputMap.action_erase_event("ui_cancel", event)


func _is_back_key(event: InputEventKey) -> bool:
    return event.keycode in [KEY_BACK, KEY_ESCAPE] or (
        event.physical_keycode in [KEY_BACK, KEY_ESCAPE])


func _input(event: InputEvent) -> void:
    if event is InputEventKey and _is_back_key(event):
        get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
        get_tree().set_quit_on_go_back(false)
