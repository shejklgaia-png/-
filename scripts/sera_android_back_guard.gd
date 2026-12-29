extends Node
## Android system Back must not exit or navigate within gameplay.
## 端末の「戻る」は、画面の左右の端から内側へのフリックでも入る。戦闘のフリックと同じ動きなので、
## hold_edges() を呼んだ場面が出ている間は、端のフリックを端末に渡さず、ゲームの操作として受け取る。
const CONTENT_VIEW: int = 0x01020002   # android.R.id.content
const WHOLE: int = 16384   # 画面より大きければよい。はみ出した分は、端末が画面の大きさに切る
var _holders: Dictionary = {}
var _held: bool = false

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


## 指のフリックで遊ぶ場面が、始まる時に呼ぶ。その場面が消えたら、自動で元に戻る。
func hold_edges(scene: Node) -> void:
    var id := scene.get_instance_id()
    if _holders.has(id):
        return
    _holders[id] = true
    scene.tree_exited.connect(_release_edges.bind(id), CONNECT_ONE_SHOT)
    _update_edges.call_deferred()


func _release_edges(id: int) -> void:
    _holders.erase(id)
    _update_edges.call_deferred()


func _update_edges() -> void:
    var hold := not _holders.is_empty()
    if hold == _held:
        return
    _held = hold
    if not OS.has_feature("android") or OS.has_feature("editor") or not Engine.has_singleton("AndroidRuntime"):
        return
    var runtime = Engine.get_singleton("AndroidRuntime")
    var activity = runtime.getActivity()
    if activity == null:
        return
    var view = activity.findViewById(CONTENT_VIEW)
    # Android 9 以前には、端のフリックの「戻る」も、この命令も無い
    if view == null or not view.has_java_method("setSystemGestureExclusionRects"):
        return
    var rects = JavaClassWrapper.wrap("java.util.ArrayList").ArrayList()
    if hold:
        rects.add(JavaClassWrapper.wrap("android.graphics.Rect").Rect(0, 0, WHOLE, WHOLE))
    # 画面の部品は、Androidの画面の係のスレッドからだけ触れる
    activity.runOnUiThread(runtime.createRunnableFromGodotCallable(
        func() -> void: view.setSystemGestureExclusionRects(rects)))
