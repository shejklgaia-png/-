extends Node3D
const Store=preload("res://scrap_yard/world/placement_records.gd")
const Yard=preload("res://scrap_yard/world/scrap_environment.gd")
const Ink=preload("res://scrap_yard/world/scrap_facility_outline.gd")
const Icon=preload("res://scrap_yard/world/facility_icon.gd")
const Kit=preload("res://scrap_yard/world/yard_kit.gd")
const TITLE="res://scenes/sera_startup_mode.tscn"
const LABELS={"NEXUS":"整備棟","LABO":"作業台","STORAGE":"倉庫"}
# Default three-building layout from the reviewed global placement record.
const CANONICAL_POSITION := {
    "NEXUS": Vector3(5.000, 0.000, -2.000),
    "LABO": Vector3(-6.100, 0.000, 4.630),
    "STORAGE": Vector3(6.770, -0.250, 5.430),
}
const CANONICAL_YAW_DEGREES := {"NEXUS": -20.0, "LABO": -20.0, "STORAGE": -75.0}
const ANCHORS={"NEXUS":"SERA_Nexus_Equivalent_Entry","LABO":"SERA_Labo_Equivalent_Entry","STORAGE":"SERA_Scrap_Storage_Interaction"}
var facilities:Dictionary={}
var markers:Dictionary={}
var pins:Dictionary={}
var committed:Dictionary={}
var selected:String="NEXUS"
var editing:=false
var _camera:Camera3D
var initial_camera_origin:Vector3
var yard:Node3D
var ink:Node
var hud:Control
var panel:PanelContainer
var bar:HBoxContainer
var readout:Label
var nudges:VBoxContainer
var _original_go_back:=true
var _original_mouse:=false
var light_for:Dictionary={}
var return_pending:=false
var genuine_commit:=false

func _ready()->void:
    _original_go_back=get_tree().quit_on_go_back
    get_tree().quit_on_go_back=false
    _original_mouse=Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch=true
    var asset:Node3D=Kit.facilities()
    add_child(asset)
    for id:String in Store.IDS:
        facilities[id]=asset.find_child(Store.MODULES[id],true,false)
        markers[id]=asset.find_child(ANCHORS[id],true,false)
        assert(facilities[id]!=null and markers[id]!=null)
    committed=Store.read_committed()
    if committed.is_empty():committed=_canonical_layout()
    else:genuine_commit=true
    _create_stage()
    _apply(committed)
    if genuine_commit: _frame_selected() # Frame a distant saved facility before the outline mask is initialized.
    yard=Yard.new();add_child(yard);yard.setup(_camera)
    ink=Ink.new();add_child(ink);ink.install(_camera,asset)
    _interface()
    get_viewport().size_changed.connect(_update.call_deferred)
    _update()
func _exit_tree()->void:
    get_tree().quit_on_go_back=_original_go_back
    Input.emulate_mouse_from_touch=_original_mouse
func _create_stage() -> void:
    var env := Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#21313c")
    env.fog_enabled=true
    env.fog_light_color=Color("#303e49")
    env.fog_light_energy=.82
    env.fog_density=.0071
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color(.80,.83,.86)
    env.ambient_light_energy=.65
    var world_env:=WorldEnvironment.new()
    world_env.environment=env
    add_child(world_env)
    var sun:=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-55,-33,0)
    sun.light_energy=.92
    sun.light_color=Color(.92,.95,1.0)
    sun.shadow_enabled=true
    add_child(sun)
    # One working lamp per building, in the building's own frame: it cannot be
    # left behind when the placement tool moves the building.
    for row:Array in [["NEXUS",Vector3(0,2.0,.1)],["LABO",Vector3(.25,1.95,.5)],["STORAGE",Vector3(0,1.38,.35)]]:
        var lamp:=OmniLight3D.new()
        lamp.position=row[1]
        lamp.light_color=Color(1,.73,.50)
        lamp.light_energy=.55
        lamp.light_specular=.0
        lamp.omni_range=5.0
        lamp.light_cull_mask=1
        (facilities[row[0]] as Node3D).add_child(lamp)
    _camera=Camera3D.new()
    _camera.name="ScrapPortraitCamera"
    _camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    _camera.keep_aspect=Camera3D.KEEP_WIDTH
    _camera.size=15.65
    add_child(_camera)
    var target:=Vector3(4.02,.65,.83)
    var az:=deg_to_rad(37.67)
    var el:=deg_to_rad(26.86)
    _camera.look_at_from_position(target+Vector3(-sin(az)*18,tan(el)*18,cos(az)*18),target)
    _camera.position -= _camera.basis.x * .55 # Leave equal portrait clearance around the three original shells.
    _camera.position += _camera.basis.z * 23.0 # Ortho projection unchanged; the near plane stays off the ground on tall phones too.
    initial_camera_origin=_camera.global_position
    _camera.current=true
func _btn(par:Control,key:String,caption:String,cb:Callable)->Button:
    var b:=Button.new()
    b.name=key;b.text=caption;b.custom_minimum_size=Vector2(53,46)
    b.add_theme_font_size_override("font_size",17)
    b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    par.add_child(b);b.pressed.connect(cb)
    return b
func _row(par:Control)->HBoxContainer:
    var h:=HBoxContainer.new();h.alignment=BoxContainer.ALIGNMENT_CENTER
    par.add_child(h);return h
func _interface()->void:
    var layer:=CanvasLayer.new();layer.layer=5;add_child(layer)
    hud=Control.new();layer.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var font:=SystemFont.new();font.font_names=PackedStringArray(["Noto Sans CJK JP","sans-serif"])
    hud.theme=Theme.new();hud.theme.default_font=font
    for id:String in Store.IDS:
        var pin:=Button.new();pin.name="Pin"+id;pin.tooltip_text=LABELS[id];pin.size=Vector2(46,46)
        pin.accessibility_name=LABELS[id];hud.add_child(pin);pins[id]=pin
        var symbol:=Icon.new();symbol.id=id;symbol.mouse_filter=Control.MOUSE_FILTER_IGNORE
        pin.add_child(symbol);symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        pin.pressed.connect(select.bind(id))
    panel=PanelContainer.new();panel.name="PlacementControls";hud.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
    var col:=VBoxContainer.new();panel.add_child(col)
    readout=Label.new();readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;readout.add_theme_font_size_override("font_size",16);col.add_child(readout)
    bar=_row(col)
    _btn(bar,"Return","起動画面へ",back)
    _btn(bar,"Edit","配置を調整",begin)
    _btn(bar,"Copy","座標をコピー",copy_record)
    var facilities_row:=_row(col)
    for id:String in Store.IDS:
        var selector:=_btn(facilities_row,"Select"+id,"",select.bind(id))
        selector.tooltip_text=LABELS[id]
        selector.accessibility_name=LABELS[id]
        var symbol:=Icon.new();symbol.id=id;symbol.mouse_filter=Control.MOUSE_FILTER_IGNORE
        selector.add_child(symbol)
        symbol.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        symbol.offset_left=-20.0;symbol.offset_top=-20.0
        symbol.offset_right=20.0;symbol.offset_bottom=20.0
    nudges=VBoxContainer.new();col.add_child(nudges)
    var dirs:=_row(nudges)
    for a:Array in [["X−",-.25,0.],["X＋",.25,0.],["Z−",0.,-.25],["Z＋",0.,.25]]:
        _btn(dirs,"Move"+str(dirs.get_child_count()),a[0],adjust.bind(Vector3(a[1],0.,a[2]),0.))
    var vertical_and_yaw:=_row(nudges)
    _btn(vertical_and_yaw,"Lower","Y−",adjust.bind(Vector3(0.,-.25,0.),0.))
    _btn(vertical_and_yaw,"Raise","Y＋",adjust.bind(Vector3(0.,.25,0.),0.))
    _btn(vertical_and_yaw,"YawLeft","↶ 5°",adjust.bind(Vector3.ZERO,-5.))
    _btn(vertical_and_yaw,"YawRight","↷ 5°",adjust.bind(Vector3.ZERO,5.))
    var r:=_row(nudges);_btn(r,"Discard","破棄して戻る",revert);_btn(r,"Commit","正規配置を確定",commit_layout)
func _canonical_layout() -> Dictionary:
    var rows := Store.capture(facilities)
    for id: String in Store.IDS:
        var p: Vector3 = CANONICAL_POSITION[id]
        var yaw: float = CANONICAL_YAW_DEGREES[id]
        rows[id]["position"] = [p.x, p.y, p.z]
        rows[id]["yaw_rad"] = deg_to_rad(yaw)
        rows[id]["rotation_deg"] = [0.0, yaw, 0.0]
    return rows

func _apply(rows:Dictionary)->void:
    for id:String in Store.IDS:
        var n:Node3D=facilities[id];var r:Dictionary=rows[id]
        n.global_position=Vector3(r.position[0],r.position[1],r.position[2])
        n.global_rotation=Vector3(0.,r.yaw_rad,0.)
func select(id:String)->void:
    if not Store.IDS.has(id):return
    selected=id
    _frame_selected()
    ink.moved()
    _update()

func _frame_selected()->void:
    var at:Vector3=(facilities[selected] as Node3D).global_position
    var area:=get_viewport().get_visible_rect()
    area.size.y*=.60
    var p:Vector2=_camera.unproject_position(at)
    if not _camera.is_position_behind(at) and area.grow(-32.).has_point(p):return
    # Fixed overview orientation; an out-of-frame facility stays reachable from the selector.
    # Slide in the view plane only, so rain haze and near plane stay as in the overview.
    var axis:=_camera.global_basis.z
    _camera.global_position=at+axis*axis.dot(initial_camera_origin-at)
func _update()->void:
    if not is_instance_valid(readout):return
    (bar.get_node("Edit") as Button).disabled=editing
    var n:Node3D=facilities[selected];var at:=n.global_position
    readout.text="%s  ·  %s   X %.2f  Y %.2f  Z %.2f  %.0f°"%["仮配置" if editing else ("確定済み" if genuine_commit else "初期配置"),LABELS[selected],at.x,at.y,at.z,rad_to_deg(n.global_rotation.y)]
    nudges.visible=editing
    for id:String in Store.IDS:
        var b:Button=pins[id];var m:Node3D=markers[id]
        b.position=(_camera.unproject_position(m.global_position)-Vector2(23,23)).round()
        b.modulate=Color("#9ef0e8") if id==selected else Color.WHITE
    yard.follow_shelter((facilities["NEXUS"] as Node3D).global_transform)
    var doors:Array[Transform3D]=[]
    for id:String in Store.IDS:doors.append((markers[id] as Node3D).global_transform)
    yard.follow_layout(doors)
    yard.place_workshop_stock(facilities["LABO"], _uses_canonical_workshop_stock())

func _uses_canonical_workshop_stock() -> bool:
    # A local layout can put other buildings anywhere, even near a saved LABO.
    # Relocate the small stock only for the full, reviewed canonical layout.
    # Arbitrary or previously confirmed arrangements keep the original stock.
    for id: String in Store.IDS:
        var facility: Node3D = facilities[id]
        if not facility.global_position.is_equal_approx(CANONICAL_POSITION[id]):
            return false
        if not is_equal_approx(wrapf(facility.global_rotation.y - deg_to_rad(CANONICAL_YAW_DEGREES[id]), -PI, PI), 0.0):
            return false
    return true
func begin()->void:
    editing=true;_update()
func adjust(delta:Vector3,yaw:float)->void:
    if not editing:return
    var n:Node3D=facilities[selected]
    var next_position:=n.global_position+delta
    if not next_position.is_finite() or not is_finite(yaw):return
    n.global_position=next_position
    n.rotate_y(deg_to_rad(yaw))
    _frame_selected()
    ink.moved();_update()
func commit_layout()->void:
    if not editing:return
    var rows:=Store.capture(facilities)
    if not Store.write_committed(rows):
        readout.text="配置を保存できませんでした。";return
    committed=rows;editing=false;genuine_commit=true;_update()
func revert()->void:
    _apply(committed);editing=false
    _camera.global_position=initial_camera_origin
    _frame_selected();ink.moved();_update()
func copy_record()->void:
    var txt:=Store.export_text(Store.capture(facilities),not editing and genuine_commit)
    if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
        DisplayServer.clipboard_set(txt);readout.text="座標をコピーしました"
    else:readout.text="この環境はクリップボード非対応です"
func back()->void:
    if editing:
        revert();readout.text="仮配置を破棄しました。起動画面へ戻れます。";return
    if return_pending:return
    return_pending=true
    if get_tree().change_scene_to_file(TITLE)!=OK:
        return_pending=false;readout.text="起動画面を開けませんでした"
func _input(event:InputEvent)->void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled();back()
func _notification(what:int)->void:
    # Window notifications traverse descendants; defer the scene-tree mutation.
    if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():back.call_deferred()
