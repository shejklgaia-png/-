extends Node3D
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const LanceFx = preload("res://scripts/sera_lance_fx.gd")
## 既存の斬撃資料から参照される定数。戦闘では旧エフェクトを生成しない。
const WHITE_FRAMES = [
    preload("res://assets/v35_cutout_frames/white_0.png"),
    preload("res://assets/v35_cutout_frames/white_1.png"),
    preload("res://assets/v35_cutout_frames/white_2.png"),
    preload("res://assets/v35_cutout_frames/white_3.png"),
    preload("res://assets/v35_cutout_frames/white_4.png"),
    preload("res://assets/v35_cutout_frames/white_5.png"),
    preload("res://assets/v35_cutout_frames/white_6.png"),
    preload("res://assets/v35_cutout_frames/white_7.png")
]
const RED_FRAMES = [
    preload("res://assets/v35_cutout_frames/red_0.png"),
    preload("res://assets/v35_cutout_frames/red_1.png"),
    preload("res://assets/v35_cutout_frames/red_2.png"),
    preload("res://assets/v35_cutout_frames/red_3.png"),
    preload("res://assets/v35_cutout_frames/red_4.png"),
    preload("res://assets/v35_cutout_frames/red_5.png"),
    preload("res://assets/v35_cutout_frames/red_6.png"),
    preload("res://assets/v35_cutout_frames/red_7.png")
]
const VOLUME_PATH = "res://assets/slash_C_volume_geometry.json"
const CUTOUT_PATH = "res://assets/v35_cutout_tiles.json"
const START_TIME: float = 0.075
const END_TIME: float = 0.485
const HEAD_TIMES := [START_TIME, 0.105, 0.130, 0.165, 0.205] # 1〜5枚目へ替わる時刻。5枚目で弧がつながり、この後は薄れて消える
const MAX_PARTICLES: int = 32
const SIDE_LENGTH: float = 1.04 # Exact authored 16 Blockbench units * 0.065 meters; never autoscale.
@export_range(0.0, 1.0, 0.05) var flat_layer_opacity: float = 1.0
@export_range(0.0, 1.0, 0.05) var volume_opacity: float = 0.34
@export_range(0.0, 1.0, 0.05) var target_overlap_opacity: float = 0.58
@export_range(0, 120, 1) var particle_rate: int = 54
@export var show_lens: bool = true
@export var enable_target_fade: bool = true
var view_camera: Camera3D
var target_node: Node3D
var player_node: Node3D
var rig_node: Node3D
var lance_fx: Node3D
var source_plane: MeshInstance3D
var use_red_palette := false

func attach_to_rig(rig_ref: Node3D) -> void:
    rig_node = rig_ref
    if rig_node == null:
        push_error("v85: no rig")
        return
    source_plane = rig_node.call("get_sword_effect_mesh") as MeshInstance3D
    if source_plane == null or source_plane.mesh == null:
        push_error("v85: authored Swordeffect not found")
        return
    source_plane.visible = false
    source_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    lance_fx = LanceFx.new()
    lance_fx.name = "LanceThrustFX"
    add_child(lance_fx)
    lance_fx.setup(rig_node)

# main・登攀・試遊場で共通の呼び口。旧ソードの弧と粒子は生成しない。
func sampling_lance() -> bool:
    return lance_fx != null and str(rig_node.call("get_equipment_selection", "weapon_r")) in preload("res://scripts/sera_hand_equipment_rules.gd").LANCES

func set_red_palette(enabled: bool) -> void:
    use_red_palette = enabled

func begin_swing(_clip_offset: float = 0.0) -> void:
    stop_swing()
    if sampling_lance():
        lance_fx.begin()

func stop_swing() -> void:
    if lance_fx != null:
        lance_fx.stop()

func finish_swing() -> void:
    stop_swing()

func on_hit(_world_hit: Vector3) -> void:
    pass

func sample_swing(base: Vector3, tip: Vector3, _clip_time: float, delta: float) -> void:
    if sampling_lance():
        lance_fx.sample(base, tip, delta)

func advance(delta: float, paused_for_hit_stop: bool) -> void:
    if lance_fx != null:
        lance_fx.advance(delta, paused_for_hit_stop)
    if source_plane != null:
        source_plane.visible = false
