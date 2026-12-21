extends Node3D
## Exactly one manual mixer for the 12 approved Argent performances.
## +Z is authored forward. The host owns horizontal world motion via root_at().
const MODEL := "res://kite_gate/KITE_Argent.glb"
const BANK := "res://kite_gate/kite_motion_bank.res"
var model: Node3D
var joints := {}
var markers: Array[Node3D] = []
var _parts: Array[Node3D] = []
var _source_pose: Array[Transform3D] = []
var _clip_names := PackedStringArray(["", "01","02","03","04","05","06","07","08","09","10","11","12"])
var _player: AnimationPlayer
var _bank: AnimationLibrary
var _infos: Dictionary
var _current := -1
var _frame := -1.0
var _linked_last := false
var _authored_floor := 0.0
var _hover_y := 0.0
var _hover_roll := 0.0

func load_model(anchor_height: float) -> bool:
    if model != null:
        return false
    _bank = load(BANK) as AnimationLibrary
    if _bank == null or _bank.get_animation_list().size() != 12:
        push_error("KITE approved motion bank is missing")
        return false
    _infos = _bank.get_meta("clips")
    # PCK updates supply the raw canonical GLB. Suppress its previous seven
    # imported animations up front instead of leaving another mixer ticking.
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        state.create_animations = false
        var bytes := FileAccess.get_file_as_bytes(MODEL)
        if parser.append_from_buffer(bytes, MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        push_error("KITE canonical Argent asset is missing")
        return false
    name="KiteAttitude"
    add_child(model)
    for old in model.find_children("*","AnimationPlayer",true,false):
        old.free()
    _authored_floor = -anchor_height
    model.position.y = _authored_floor
    model.scale=Vector3.ONE*float(_bank.get_meta("unit_m"))
    var named:={}
    for n in model.find_children("*","MeshInstance3D",true,false):
        named[String(n.name)]=n
    for source in _bank.get_meta("parts"):
        var key:=String(source).replace(".","_")
        var part:=named.get(key) as Node3D
        if part==null:
            push_error("KITE native rig does not contain "+key)
            return false
        _parts.append(part)
    joints={"Chest":named.Pectoral,"Pelvis":named.Pelvis,"Wing_L":named.Wing_L,"Wing_R":named.Wing_R}
    # Actual extremities instead of GLB-pivot guesses; markers cost no geometry.
    for row: Array in _bank.get_meta("camera_markers"):
        var anchor:=Marker3D.new()
        (named[row[0]] as Node3D).add_child(anchor)
        var p:Array=row[1]
        anchor.position=Vector3(p[0],p[1],p[2]);markers.append(anchor)
    _player=AnimationPlayer.new()
    _player.name="ApprovedMotion"
    _player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    model.add_child(_player)
    _player.root_node=NodePath("..")
    if _player.add_animation_library(&"",_bank)!=OK:
        return false
    # Manual evaluation even while blending; no autonomous _process/_physics_process.
    return true

func clip_info(id: int) -> Dictionary:
    return _infos.get(id, {})

func root_at(id: int,framef: float) -> Vector3:
    if not _infos.has(id):
        return Vector3.ZERO
    var roots:PackedVector2Array=_infos[id].roots
    var f:=clampf(framef,0,roots.size()-1)
    var k:=floori(f)
    var v:=roots[k].lerp(roots[mini(k+1,roots.size()-1)],f-k)
    return Vector3(v.x,0,v.y)

func apply_frame(id:int,framef:float) -> void:
    if _player==null or not _infos.has(id):
        return
    var f:=clampf(framef,0,int(_infos[id].frames)-1)
    if _current==id and is_equal_approx(f,_frame) and not _linked_last:
        return
    if _current!=id:
        _player.play(StringName(_clip_names[id]),0.0)
        _current=id
    # update_only suppresses non-pose tracks; retail bank contains none anyway.
    _player.seek(f/60.0,true,true)
    _frame=f
    _linked_last=false

func capture_link() -> void:
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i]=_parts[i].transform

func apply_frame_linked(id:int,framef:float,alpha:float) -> void:
    apply_frame(id,framef)
    if _source_pose.is_empty() or alpha>=1.0:
        _source_pose.clear()
        return
    var a:=clampf(alpha,0,1)
    for i in _parts.size():
        _parts[i].transform=_source_pose[i].interpolate_with(_parts[i].transform,a)
    _linked_last=true

# A presentation offset on the canonical rig, never on its authored clips.
# Both world hit sockets and silhouette marks are sampled after this.
func apply_hover(lift: float, roll: float) -> void:
    if is_equal_approx(lift,_hover_y) and is_equal_approx(roll,_hover_roll):
        return
    _hover_y = lift
    _hover_roll = roll
    model.position.y = _authored_floor + lift
    model.rotation.z = roll

func set_broken_wings(left:bool,right:bool) -> void:
    # Active battle state (not a move preview) owns actual visible modules.
    (joints.Wing_L as Node3D).visible=not left
    (joints.Wing_R as Node3D).visible=not right
