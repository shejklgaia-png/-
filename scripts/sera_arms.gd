extends "res://scripts/sera_claw.gd"
## 両手の武器のコンボセット10種（ツインブレード・ナックル・ポール・両手剣・長剣・刀）。
## クローと同じ全身姿勢の経路を使い、動きの表と段のつながりは assets/arms/poses.gd から読む。
## 両手剣(GS・AXH)・長剣(LSA〜LSH)・刀(K・KTA・KTB)・クロー(CLA〜CLJ)は、コンボスロットに入れた時だけここを通る。
const Bank = preload("res://assets/arms/poses.gd")
const ARMS := HandRules.ARMS
const STRIKE_HEAD := "Claw_0_"
const RETURN_HEAD := "Claw_Return_"
const MODEL := "res://models/modular/%s_Arms.glb"
const Energy = preload("res://scripts/sera_energy_fist.gd")
const Pile = preload("res://scripts/sera_pile.gd")
const PileSet = preload("res://scripts/sera_pile_set.gd")
const CarrySeat = preload("res://scripts/sera_carry_seat.gd")
const Scrap = preload("res://scripts/sera_scrap_fit.gd") # 左右で手の形が違う機体の握り
# 刀の型式と、部品の置き場所・塗装の名前。先頭の K が、もとの刀
const KATANA_MODELS := {"K": ["res://models/modular/WR03_K.glb", "WR03."], "KTA": ["res://models/modular/KTA.glb", "KTA."], "KTB": ["res://models/modular/KTB.glb", "KTB."]}
# 腕ごとの握りの位置(右手から見た位置)。左は左右を返す。WHTとARIAは、柄が曲げた指の内側に当たる所。ほかは大剣と同じ値
const GRIPS := {
    "WHT": Vector3(0.168, -0.058, 0.0), "ARIA": Vector3(0.170, -0.058, 0.0),
    "S04": Vector3(0.139, -0.002, -0.009), "NEON": Vector3(0.108, -0.045, 0.0), "S01": Vector3(0.112, -0.068, 0.0),
    "S13": Vector3(0.1155, -0.0480, -0.030), "FIN": Vector3(0.088, -0.047, 0.0), "R07": Vector3(0.1460, -0.0660, 0.0),
    "ORG": Vector3(0.112, -0.040, 0.0), "PAK": Vector3(0.121, -0.054, 0.0), "AST": Vector3(0.08085, -0.049, 0.0),
    "SUI": Vector3(0.098, -0.037, 0.0), "IVR": Vector3(0.098, -0.037, 0.0), "RBA": Vector3(0.098, -0.037, 0.0),
    "RBC": Vector3(0.098, -0.037, 0.0), "RBG": Vector3(0.098, -0.037, 0.0), "RBH": Vector3(0.098, -0.037, 0.0), "MAR": Vector3(0.098, -0.037, 0.0),
    "HWK": Vector3(0.0882, -0.0381, 0.0), "DOM": Vector3(0.1147, -0.0376, 0.0), "GRN": Vector3(0.1147, -0.0376, 0.0), "RIN": Vector3(0.1386, 0.0012, 0.0), "VAL": Vector3(0.0904, -0.0711, 0.0), "OBS": Vector3(0.097, -0.0469, 0.0), "SND": Vector3(0.0989, -0.0407, 0.0), "SWF": Vector3(0.0975, -0.0558, 0.0),
    "RNG": Vector3(0.094311, -0.035073, 0.0), "MNO": Vector3(0.090211, -0.036885, 0.0),
    "SPK": Vector3(0.102512, -0.035073, 0.0), "TAL": Vector3(0.087916, -0.035073, 0.0),
    "BLD": Vector3(0.098412, -0.033262, 0.0), "WHL": Vector3(0.08201, -0.035979, 0.0),
    "KRG": Vector3(0.0392, -0.0494, 0.0), "TIN": Vector3(0.0870679, -0.0559722, 0.0), "C": Vector3(0.125, -0.041, -0.015),
    "A": Vector3(0.12969, 0.0, -0.065), "B": Vector3(0.12969, 0.0, -0.065),
    "DME": Vector3(0.1387, -0.016, -0.0538), "SOH": Vector3(0.1387, -0.0176, -0.0547)}
# 前腕の太さに合わせたナックルの大きさと、腕に沿った差し込み(m)
const CUFFS := {
    "WHT": Vector2(1.0, 0.0), "R07": Vector2(1.16, 0.030), "S04": Vector2(1.06, 0.0), "S13": Vector2(1.08, 0.020),
    "NEON": Vector2(0.90, 0.0), "KRG": Vector2(0.90, 0.0), "AST": Vector2(0.90, 0.0), "TIN": Vector2(0.94, 0.0),
    "RBA": Vector2(0.90, 0.0), "RBC": Vector2(0.90, 0.0), "RBH": Vector2(0.90, 0.0), "RBG": Vector2(1.06, 0.0), "SUI": Vector2(1.06, 0.0),
    "BEN": Vector2(0.92, 0.0), "BAN": Vector2(0.92, 0.0), "MAR": Vector2(0.96, 0.0), "MAK": Vector2(1.06, 0.0), "HKG": Vector2(1.04, 0.0), "LPS": Vector2(1.0, 0.0), "LNX": Vector2(1.0, 0.0), "SHR": Vector2(1.0, 0.0), "CRW": Vector2(1.0, 0.0),
    "FLR": Vector2(1.0, 0.0),
    "DME": Vector2(1.0, 0.0), "SOH": Vector2(1.0, 0.0),
    "RAI": Vector2(1.06, 0.0),
    "TAR": Vector2(1.06, 0.0),
    "FUJ": Vector2(1.06, 0.0),
    "HWK": Vector2(0.96, 0.0), "DOM": Vector2(1.04, 0.0), "GRN": Vector2(1.04, 0.0), "RIN": Vector2(1.06, 0.0), "VAL": Vector2(0.96, 0.0), "OBS": Vector2(0.96, 0.0), "SND": Vector2(1.02, 0.0), "SWF": Vector2(0.95, 0.0),
    "RNG": Vector2(0.90, 0.0), "MNO": Vector2(0.94, 0.0), "SPK": Vector2(0.90, 0.0), "TAL": Vector2(0.90, 0.0), "BLD": Vector2(0.90, 0.0), "WHL": Vector2(0.90, 0.0)}
# ツインブレードを載せる、前腕の甲の高さ(m)
const SEAT := {
    "WHT": 0.129, "R07": 0.192, "S04": 0.103, "S13": 0.148, "NEON": 0.046, "KRG": 0.084, "AST": 0.113, "TIN": 0.066,
    "FIN": 0.139, "ORG": 0.131, "PAK": 0.141, "S01": 0.111, "C": 0.100, "ARIA": 0.115,
    "SUI": 0.206, "IVR": 0.172, "RBA": 0.050, "RBC": 0.095, "RBG": 0.187, "RBH": 0.042, "MAR": 0.125,
    "GAI": 0.142, "KAM": 0.127, "BEN": 0.088, "BAN": 0.066, "MAK": 0.183, "HKG": 0.168, "LPS": 0.095, "LNX": 0.095, "SHR": 0.085, "CRW": 0.085, "FLR": 0.085, "DME": 0.149, "SOH": 0.159,
    "RAI": 0.155,
    "TAR": 0.172,
    "FUJ": 0.225,
    "HWK": 0.106, "DOM": 0.169, "GRN": 0.19, "RIN": 0.163, "VAL": 0.092, "OBS": 0.17, "SND": 0.105, "SWF": 0.086,
    "RNG": 0.089, "MNO": 0.114, "SPK": 0.084, "TAL": 0.097, "BLD": 0.096, "WHL": 0.082}
const SEAT_LEFT := {"GAI": 0.118, "KAM": 0.117} # 左の前腕だけ形が違う機体
const SEAT_DEFAULT := 0.120
const RAIL := 0.049 # 台座の底から刃の中心まで
const ALONG := 0.17 # ひじから台座の中心まで
# ナックルの、手首から拳の中心までの距離(m)
const FIST := 0.085
# 軌跡に使う、刃の[根元, 先端]。ポールは両端
const EDGE := {
    "TBA": [-0.14, -0.76], "TBB": [-0.14, -0.78], "TBC": [-0.14, -0.75], "TBD": [-0.14, -0.68], "TBE": [-0.10, -0.66],
    "PLA": [-0.80, -1.17, 1.00, 1.12], "PLB": [-0.74, -1.18, 1.00, 1.16], "PLC": [-0.78, -1.08, 0.78, 1.08],
    "PLD": [-0.86, -1.14, 0.94, 1.14], "PLE": [-0.74, -1.12, 0.74, 1.12],
    "GS": [-0.80, -1.88], "AXH": [-0.90, -1.74], "GSA": [-0.80, -1.86], "GSB": [-0.80, -1.82], "GSC": [-0.80, -1.86], "K": [-0.70, -1.52], "KTA": [-0.70, -1.52], "KTB": [-0.70, -1.52],
    "LSA": [-0.80, -1.86], "LSB": [-0.80, -1.86], "LSC": [-0.80, -1.86], "LSD": [-0.80, -1.86],
    "LSE": [-0.80, -1.86], "LSF": [-0.80, -1.86], "LSG": [-0.80, -1.86], "LSH": [-0.80, -1.86]}
const FLOAT_HEIGHT := 0.22 # 溜めの間に浮く高さ(m)
const FLOAT_BOB := 0.03 # その間の上下の幅(m)
const FLOAT_NEAR := Vector2(3.0, 5.5) # 斬る高さまで上がっておく相手との距離(m)。遠いほど低く飛ぶ
const FLOAT_SECONDS := 1.3 # 上下1回の時間(秒)
# 溜めながら飛ぶ時は、腰が先に進み、上半身と脚が少し遅れてついてくる。胸から上と剣は、溜めの構えのまま動かさない
const FLOAT_COLUMNS := [0, 8, 16, 32, 72, 128] # 腰、腹、胸、頭、左右のももの列
const FLOAT_HIP := 0.20 # 腰が飛ぶ向きへ先に出る長さ(m)
const FLOAT_LEGS := 0.20 # 脚が後ろへなびく傾き(ラジアン)
const FLOAT_STILL := 0.48 # 腰の小さな揺れを、足先へ伝えないために脚を戻す傾き(ラジアン)
const FLOAT_BACK := 0.42 # 腰から胸までが後ろへ残る傾き(ラジアン)
const FLOAT_PELVIS := 0.3 # そのうち、腰そのものが傾く割合。残りは腹で反る
const FLOAT_BEND := 0.24 # 溜めの間、胸の正面へ曲げた後の胸の傾き(ラジアン)。腹と胸で半分ずつ曲げる
const FLOAT_BEND_MAX := 0.50 # そのために足してよい曲げの上限
const FLOAT_BEND_BACK := 0.06 # 曲げた分だけ腰を後ろへ引き、剣の位置を保つ(m)
const FLOAT_CHEST := 0.09 # 胸が遅れて残る傾き(ラジアン)。肩、腕、剣も一緒に揺れる
const FLOAT_HEAD := 0.07 # 頭が遅れて残る傾き(ラジアン)
const FLOAT_WAVE := 0.035 # 腹から頭へ順に伝わる小さな揺れ(ラジアン)。止まっている時は半分
const FLOAT_WAVE_LATE := 0.7 # 1つ上の部位へ伝わるまでの遅れ(揺れの角度)
# 首が見える作りの頭と胴だけ、頭が胸と逆を向く構えや、頭を残して振る間に、首を胸へ沈める。首の前側が普段の立ち姿より長く見えないように
const NECK_SETS := ["WHT", "D02"]
# 技 → [コマ, 沈める長さ(m)]。tools/heavy_meas で、首の見える長さを普段の33〜53mmと比べて決めた
const NECK_SINK := {
    "GHEAVY_1": [[2, 0.0], [12, 0.035], [26, 0.045]], "GHEAVY_A1": [[2, 0.045], [9, 0.034], [22, 0.0]],
    "GHEAVY_2": [[4, 0.0], [26, 0.040]], "GHEAVY_A2": [[8, 0.045], [13, 0.048], [17, 0.030], [25, 0.0]],
    "GHEAVY_3": [[2, 0.0], [16, 0.025], [40, 0.050]], "GHEAVY_A3": [[4, 0.050], [14, 0.036], [23, 0.020], [28, 0.0]]}
const FLOAT_SPRING := 7.5 # 遅れてついてくる揺れの速さ(ラジアン/秒)
const FLOAT_DAMP := 0.5 # その揺れの収まり方(1で揺り戻しなし)
const FLOAT_SWAY := Vector2(0.16, 0.10) # 飛んでいる間の小さな揺らぎ(横、前後)。最高速のなびき方を1とした割合
var drift := Vector2.ZERO # 溜めながら飛んでいる向き。腰はこれに付く
var trail := Vector2.ZERO # 遅れてついてくる、腹の向き
var legs := Vector2.ZERO # 脚の向き。揺り戻しも小さな揺れも付けず、静かについていく
var _legs_lead := Vector2.ZERO
var _hip_sway := Vector2.ZERO # drift のうち、小さな揺れの分
var crest := Vector2.ZERO # さらに遅れてついてくる、胸の向き
var nod := Vector2.ZERO # いちばん遅れる、頭の向き
var bend := 0.0 # 胸の正面へ曲げている割合
var _bend_lead := 0.0
var _trail_speed := Vector2.ZERO
var _crest_speed := Vector2.ZERO
var neck_shown := false # 首が見える作りの頭と胴を着けているか
var _neck_keys: Array = []
var _neck_frame := 0.0
var _wave := 0.0 # 小さな揺れの強さ
var _sway_clock := 0.0
var charge_level := 0 # タップで溜める技の、今の段
const HELD := ["POLE", "GREAT", "KATANA"] # 柄を握る武器種
# 道具と刃の、床に近づく角
const KMB_LOW := [Vector3(0.716, 0.169, 0.058), Vector3(0.500, -0.191, -0.099), Vector3(0.670, -0.141, 0.155), Vector3(0.505, 0.164, -0.155), Vector3(0.712, -0.110, -0.102), Vector3(0.506, 0.175, 0.143), Vector3(0.501, -0.183, 0.114), Vector3(0.675, 0.205, -0.115)]
const KMB_LOW_L := [Vector3(-0.708, 0.043, -0.018), Vector3(-0.704, -0.016, 0.035), Vector3(-0.609, -0.072, -0.030), Vector3(-0.611, 0.083, 0.010)]
const MKB_LOW := [Vector3(0.616, 0.009, -0.022), Vector3(0.435, 0.187, 0.011), Vector3(0.560, 0.131, 0.022), Vector3(0.536, -0.084, 0.036), Vector3(0.575, 0.007, 0.054), Vector3(0.399, -0.140, -0.013)]
const MKB_LOW_L := [Vector3(-0.488, 0.027, 0.001), Vector3(-0.474, -0.079, 0.057), Vector3(-0.480, -0.079, 0.001), Vector3(-0.482, 0.027, 0.058)]
const BDB_LOW := [Vector3(1.034, -0.086, -0.090), Vector3(0.861, -0.048, -0.111)]
const BDB_LOW_L := [Vector3(-1.034, -0.086, -0.090), Vector3(-0.861, -0.048, -0.111)]
# 腕に作り付けの武器（道具腕と長刃腕）。形は腕の部品なので付け外しはせず、軌跡と床よけに使う点だけを持つ。
# joint=点を測る関節、R・L=[根元, 先端]と、床に近い角。左右とも、その関節から見た位置(m)
const BUILT := {
    "KMB": {"joint": "Hand_", "R": [Vector3(0.42, 0.02, 0.0), Vector3(0.58, -0.19, 0.0)], "L": [Vector3(-0.42, 0.0, 0.0), Vector3(-0.70, 0.01, 0.0)],
        "low_R": KMB_LOW, "low_L": KMB_LOW_L},
    "MKB": {"joint": "Hand_", "R": [Vector3(0.36, -0.02, 0.0), Vector3(0.54, -0.13, 0.0)], "L": [Vector3(-0.24, 0.0, 0.0), Vector3(-0.47, 0.0, 0.0)],
        "low_R": MKB_LOW, "low_L": MKB_LOW_L},
    "BDB": {"joint": "Forearm_", "R": [Vector3(0.62, -0.03, -0.08), Vector3(1.03, -0.09, -0.09)], "L": [Vector3(-0.62, -0.03, -0.08), Vector3(-1.03, -0.09, -0.09)],
        "low_R": BDB_LOW, "low_L": BDB_LOW_L},
    "RAF": {"joint": "Hand_", "R": [Vector3(0.060, 0.000, 0.000), Vector3(0.420, 0.000, 0.000)], "L": [Vector3(-0.060, 0.000, 0.000), Vector3(-0.420, 0.000, 0.000)],
        "low_R": [Vector3(0.262, 0.000, 0.000), Vector3(0.100, 0.075, 0.000), Vector3(0.100, -0.075, 0.000), Vector3(0.100, 0.000, 0.065), Vector3(0.100, 0.000, -0.065), Vector3(-0.060, 0.145, 0.000), Vector3(-0.060, -0.145, 0.000), Vector3(-0.060, 0.000, 0.145), Vector3(-0.060, 0.000, -0.145)],
        "low_L": [Vector3(-0.262, 0.000, 0.000), Vector3(-0.100, 0.075, 0.000), Vector3(-0.100, -0.075, 0.000), Vector3(-0.100, 0.000, 0.065), Vector3(-0.100, 0.000, -0.065), Vector3(0.060, 0.145, 0.000), Vector3(0.060, -0.145, 0.000), Vector3(0.060, 0.000, 0.145), Vector3(0.060, 0.000, -0.145)]},
    "TAF": {"joint": "Hand_", "R": [Vector3(-0.100, 0.000, 0.000), Vector3(0.240, 0.000, 0.000)], "L": [Vector3(0.100, 0.000, 0.000), Vector3(-0.240, 0.000, 0.000)],
        "low_R": [Vector3(0.225, 0.130, 0.000), Vector3(0.225, -0.130, 0.000), Vector3(0.225, 0.000, 0.130), Vector3(0.225, 0.000, -0.130), Vector3(0.020, 0.178, 0.000), Vector3(0.020, -0.180, 0.000), Vector3(0.020, 0.000, 0.195), Vector3(0.020, 0.000, -0.161), Vector3(-0.200, 0.170, 0.000), Vector3(-0.200, -0.170, 0.000)],
        "low_L": [Vector3(-0.225, 0.130, 0.000), Vector3(-0.225, -0.130, 0.000), Vector3(-0.225, 0.000, 0.130), Vector3(-0.225, 0.000, -0.130), Vector3(-0.020, 0.178, 0.000), Vector3(-0.020, -0.180, 0.000), Vector3(-0.020, 0.000, 0.195), Vector3(-0.020, 0.000, -0.161), Vector3(0.200, 0.170, 0.000), Vector3(0.200, -0.170, 0.000)]},
    "FUF": {"joint": "Hand_", "R": [Vector3(-0.020, 0.000, 0.000), Vector3(0.300, 0.000, 0.000)], "L": [Vector3(0.020, 0.000, 0.000), Vector3(-0.300, 0.000, 0.000)],
        "low_R": [Vector3(0.140, 0.112, 0.000), Vector3(0.140, -0.112, 0.000), Vector3(0.140, 0.000, 0.085), Vector3(0.140, 0.000, -0.125), Vector3(0.000, 0.198, 0.000), Vector3(0.000, -0.198, 0.000), Vector3(0.000, 0.000, 0.218), Vector3(0.000, 0.000, -0.184)],
        "low_L": [Vector3(-0.140, 0.112, 0.000), Vector3(-0.140, -0.112, 0.000), Vector3(-0.140, 0.000, 0.085), Vector3(-0.140, 0.000, -0.125), Vector3(-0.000, 0.198, 0.000), Vector3(-0.000, -0.198, 0.000), Vector3(-0.000, 0.000, 0.218), Vector3(-0.000, 0.000, -0.184)]}}
# 両手剣と刀の部品の軸を、刃先 -Z・刃 +X・右手の握りが原点の向きへ直す
const GREAT_SEAT := Transform3D(Basis(Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)), Vector3(0, 0, -0.04))
const KATANA_SEAT := Transform3D(Basis.IDENTITY, Vector3(-0.117, -0.013, 0.06))
# 鞘は、もとの刀と同じく左の前腕（ひじ側）に付いている。左前腕から見た、納めた刀の柄を握る所と、鞘の両端
const SAYA_GRIP := Vector3(-0.934, 0.013, 0.476)
const SAYA_MOUTH := Vector3(-0.78, 0.0, 0.43)
const SAYA_TAIL := Vector3(0.76, 0.0, 0.43)
const SAYA_PIVOT := Vector3(-0.1755, 0.0, 0.299) # 前腕へ付く支点。鞘はここで向きを変える
static var rows := PackedByteArray()
static var names: Array = []
var piles := {} # パイルバンカーの仕掛け（型式 → 仕掛け）
var pile: RefCounted: # いま持っているパイルバンカーの仕掛け
    get: return piles.get(worn)
var _playing := {} # いま再生している技の表。技の外では空
var greatsword: RefCounted
var claws: RefCounted # 既存のクロー。形・大きさ・爪の開閉は、そちらの決まりをそのまま使う
## 連打の速さで変わる再生速度（旋武だけ）
var rate := 1.0
# 背の高い相手には、攻撃の間だけ体ごと浮き上がり、ふだんの打点(床から REACH_HEIGHT)を狙いの中ほどへ近づける
const REACH_HEIGHT := 1.6
const LIFT_MAX := 0.7
const LIFT_STEP := 0.045 # 1コマで変わる上限(m)
# 両手剣・刀・旋武は、技ごとに刃が通る高さ(strike)が分かっているので、狙いの真ん中へ正確に合わせる
const STRIKE_LIFT_MAX := 1.3
const STRIKE_LIFT_STEP := 0.06
var ground := 0.0 # 機体の足元の高さ
var goal := AABB() # 狙っている箱。標的がなければ大きさ0
var lift := 0.0
# 体格の違う機体では、肩の高さが標準機とずれる。その分だけ、当てる高さの見積もりを直す
const SPINE := ["Waist", "Torso", "Chest"]
const STANDARD := [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.132962, 0.006332), Vector3(0.26434, 0.150373, 0.075978)]
const STANDARD_WAIST := 1.0175 # 標準機の腰の付け根（床から, m）
var frame_offset := 0.0
var beyond := 0.0 # 体の上げ下げだけでは届かない、残りの高さ(m)。胸ごと傾けて補う（sera_strike_aim.gd）
var _lift_tick := -1
var _katana_drawn := {} # 刀の型式 → 右手に持つ部品
var _katana_shown := "K" # いま装備している刀
## 刀を納めた後。抜いて構えるコンボ(ヘビィ)も、次に斬るまでは納めた構えで待つ
var stowed := false
var _case: Node3D # もとの刀の鞘の支点
var _case_rest := Quaternion.IDENTITY
var _live := {}
var energy := Energy.new() # 格闘腕の拳をつつむエネルギー
var _mark: MeshInstance3D

static func clip_names() -> Array:
    if names.is_empty():
        names = Bank.CLIPS.keys()
    return names

static func strike_clips() -> Array:
    return clip_names().map(func(n: String) -> String: return STRIKE_HEAD + n)

static func return_clips() -> Array:
    return clip_names().map(func(n: String) -> String: return RETURN_HEAD + n)

func style() -> String:
    if BUILT.has(worn):
        return "BUILT"
    var group := HandRules.weapon_class(worn)
    if group == "LONG":
        return "GREAT" # 長剣の形・握り・動きは両手剣と同じ。選ぶコンボセットだけが別
    return group if not group.is_empty() else "TWIN"

func combo_name() -> String:
    var chosen := HandRules.combo_for(worn)
    return chosen if not chosen.is_empty() else "RUSH"

func combo() -> Dictionary:
    return _nearer() if PileSet.NEAR.has(worn) else Bank.COMBOS[combo_name()]

## 白いパイルバンカー: 技は「ブリーチ」のまま、武器ごとの動きの行を使う。杭の届く長さが短い分だけ、近くまで寄って打つ
var _near := {}
func _nearer() -> Dictionary:
    if not _near.has(worn):
        var row: Dictionary = (Bank.COMBOS[combo_name()] as Dictionary).duplicate()
        row.stages = [PileSet.CLIP[worn]]
        for label in ["reach", "stop"]:
            row[label] = float(row[label]) - float(PileSet.NEAR[worn])
        _near[worn] = row
    return _near[worn]

func clip_info(label: String) -> Dictionary:
    return Bank.CLIPS.get(label.trim_prefix(STRIKE_HEAD), {})

func move_of(label: String) -> Dictionary:
    return Bank.MOVES.get(label.trim_prefix(STRIKE_HEAD), {})

# ---- コンボの問い合わせ（main.gd）
## 段の数。終わりのないコンボは大きな数を返す
func stage_total() -> int:
    var count := int(combo().count)
    return count if count > 0 else 100000

func first_clip() -> String:
    return STRIKE_HEAD + str((combo().stages as Array)[0])

## 今の動きと段から、入力 way で続く動き。[クリップ, 段]。続かなければ空。"@again" は接近からやり直す
func route(label: String, stage: int, way: String, far := false) -> Array:
    var table: Dictionary = clip_info(label).get("next", {})
    if far and table.has(way + "_far"):
        way += "_far"
    if not table.has(way):
        return []
    var found: Array = table[way]
    var next := maxi(0, stage + int(found[1]))
    var clip := str(found[0])
    if clip == "@again":
        return [clip, 0]
    if next >= stage_total():
        return []
    if clip == "@next":
        clip = str((combo().stages as Array)[next])
    return [STRIKE_HEAD + clip, next]

## 今の動きから、フリックで続けられるか
func takes_flick(label: String, stage: int) -> bool:
    return ["F", "R", "B", "L"].any(func(way: String) -> bool: return not route(label, stage, way).is_empty())

func has_flicks() -> bool:
    return (combo().stages as Array).any(func(n: String) -> bool:
        var table: Dictionary = Bank.CLIPS[n].next
        return table.has("F") or table.has("R") or table.has("L") or table.has("B"))

## 1秒あたりの連打数から再生速度
func tap_rate(per_second: float) -> float:
    var taps: Array = combo().get("taps", [])
    return 1.0 if taps.is_empty() else clampf(remap(per_second, float(taps[2]), float(taps[3]), float(taps[0]), float(taps[1])), float(taps[0]), float(taps[1]))

func install(bones: Dictionary, register: Callable) -> void:
    if rows.is_empty():
        rows = Marshalls.base64_to_raw(Bank.FRAMES).decompress(Bank.BYTES, FileAccess.COMPRESSION_GZIP)
    if rows.size() != Bank.COUNT * Bank.STRIDE:
        push_warning("Arms pose table unavailable")
        return
    for uid in bones:
        var bone: Node3D = bones[uid]
        var label := String(bone.name)
        var col := Bank.JOINTS.find(label.trim_prefix("Bird_"))
        if col < 0 or (joints.has(label) and not label.begins_with("Bird_")):
            continue
        columns[uid] = col * 8
        if label.begins_with("Bird_"):
            continue
        joints[label] = bone
        if label in LEG_JOINTS:
            _legs[col * 8] = true
        if label in ARM_NAMES:
            arm_columns[uid] = col * 8
    if not joints.has("Hand_R") or not joints.has("Hand_L"):
        return
    # 腕に作り付けの武器の代わりに置く、形のない印
    _mark = MeshInstance3D.new()
    _mark.name = "Built_Mark"
    _mark.mesh = ArrayMesh.new()
    _mark.visible = false
    joints["Hand_R"].add_child(_mark)
    for set_id: String in ARMS:
        var source := _scene(MODEL % set_id)
        if source == null:
            push_warning("Missing arms: " + set_id)
            continue
        var bunker: bool = ARMS[set_id] == "PILE" # 右の前腕の甲へ載せる
        var fore: bool = ARMS[set_id] == "TWIN" or bunker # 前腕から刃が伸びる
        for raw in source.find_children("*", "MeshInstance3D", true, false):
            var piece := raw as MeshInstance3D
            var side := "L" if String(piece.name).ends_with("_L") else "R"
            if fore and not bunker:
                side = "R" if side == "L" else "L" # 甲へ伏せて載せるので、左右の部品が入れ替わる
            var holder: Node3D = _roots.get(set_id + side) if bunker else null # 動く部品が多いので、受けは1つにまとめる
            if holder == null:
                holder = _holder("%s_Hold_%s" % [set_id, side], joints[("Forearm_" if fore else "Hand_") + side])
            _claim(piece, holder)
            piece.transform = Transform3D.IDENTITY
            piece.set_meta("sera_equipment_set", set_id)
            piece.set_meta("sera_equipment_slot", "weapon_r")
            piece.set_meta("sera_paint_region_id", String(piece.name))
            register.call(set_id, "weapon_r", piece)
            _roots[set_id + side] = holder
        if bunker:
            piles[set_id] = PileSet.new(set_id) if PileSet.KIT.has(set_id) else Pile.new()
            piles[set_id].bind(_roots[set_id + "R"])
        source.queue_free()
    for set_id: String in KATANA_MODELS:
        _install_katana(set_id)
    _case = (joints["Forearm_L"] as Node3D).find_child("Katana_l2", true, false) as Node3D
    if _case != null:
        _case_rest = _case.quaternion
    if greatsword != null:
        for set_id: String in greatsword.blades:
            _roots[set_id + "R"] = greatsword.blades[set_id]
    sample(0.0)

func _scene(path: String) -> Node3D:
    if ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            return scene.instantiate() as Node3D
    return null

func _holder(label: String, joint: Node3D) -> Node3D:
    var holder := Node3D.new()
    holder.name = label
    joint.add_child(holder)
    return holder

func _claim(piece: MeshInstance3D, holder: Node3D) -> void:
    if piece.get_parent() != null:
        piece.get_parent().remove_child(piece)
    piece.owner = null
    piece.visible = false
    piece.set_meta("sera_preserve_imported_mesh", true)
    piece.set_meta("sera_graphics_outline_category", "part")
    piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    holder.add_child(piece)

# コンボセットを入れた刀の、右手に持つ刀。鞘と納めた刀は、もとの刀の部品（左前腕）をそのまま使う
func _install_katana(set_id: String) -> void:
    _katana_drawn[set_id] = []
    var source := _scene(KATANA_MODELS[set_id][0])
    if source == null:
        return
    var hand := _holder(set_id + "_Hold_R", joints["Hand_R"])
    for part: String in ["Blade", "Hilt"]:
        var found := source.find_child(part, true, false) as MeshInstance3D
        if found == null:
            continue
        var piece := MeshInstance3D.new()
        piece.name = "%s_%s_Hand" % [set_id, part]
        piece.mesh = EquipmentAtlas.mesh(found.mesh)
        _claim(piece, hand)
        piece.transform = KATANA_SEAT
        piece.set_meta("sera_paint_region_id", str(KATANA_MODELS[set_id][1]) + part)
        (_katana_drawn[set_id] as Array).append(piece)
    source.queue_free()
    _roots[set_id + "R"] = hand

func _katana_active() -> bool:
    return HandRules.is_katana(worn) and _live.get("K", false)

# 鞘の向き（支点まわり）
func _case_turn() -> Quaternion:
    return _quat(a + 176).slerp(_quat(b + 176), weight)

func _case_point(at: Vector3) -> Vector3:
    return SAYA_PIVOT + _case_turn() * (at - SAYA_PIVOT)

func katana_drawn() -> bool:
    return not rows.is_empty() and _scalar(168) > 0.5

## 刀の表示。もとの刀に塗った色もそろえる
func show_katana(native: Array = [], held := false, set_id := "") -> void:
    if not set_id.is_empty() and set_id != _katana_shown:
        for piece: MeshInstance3D in _katana_drawn.get(_katana_shown, []):
            piece.visible = false
        _katana_shown = set_id
    var pieces: Array = _katana_drawn.get(_katana_shown, [])
    if not native.is_empty():
        _live["K"] = held
        for piece: MeshInstance3D in pieces:
            for raw in native:
                var first := raw as MeshInstance3D
                if first != null and first.get_meta("sera_paint_region_id", "") == piece.get_meta("sera_paint_region_id") and first.mesh != null and first.mesh.get_surface_count() == piece.mesh.get_surface_count():
                    for i in piece.mesh.get_surface_count():
                        piece.set_surface_override_material(i, first.get_active_material(i))
                    break
    for piece: MeshInstance3D in pieces:
        piece.visible = _live.get("K", false) and katana_drawn()
    if is_instance_valid(_case):
        _case.quaternion = _case_turn() if _live.get("K", false) else _case_rest

## コンボの握りで右手に持っている刀身
func held_blade() -> MeshInstance3D:
    for piece: MeshInstance3D in _katana_drawn.get(_katana_shown, []):
        if String(piece.get_meta("sera_paint_region_id", "")).ends_with("Blade"):
            return piece
    return null

## 納刀の間は、普段の刀の部品に見た目を譲る
func hide_katana() -> void:
    for piece: MeshInstance3D in _katana_drawn.get(_katana_shown, []):
        piece.visible = false

func wear(set_id: String) -> void:
    if worn == set_id:
        return
    worn = set_id
    stowed = false
    rate = 1.0
    frame_offset = 0.0
    sword = null
    if style() == "BUILT":
        sword = _mark
        return
    if style() == "CLAW":
        claws.wear("")
        claws.wear(set_id)
        sword = claws.sword
        return
    var holder: Node3D = _roots.get(set_id + "R")
    if holder is MeshInstance3D:
        sword = holder
    elif holder != null:
        sword = holder.get_child(0) as MeshInstance3D

func install_clips(clips: Dictionary) -> void:
    var all := clip_names()
    for i in all.size():
        var info: Dictionary = Bank.CLIPS[all[i]]
        var seconds := float(info.length) / FPS
        clips[STRIKE_HEAD + all[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_stage": i}
        seconds = float(info.total - info.length) / FPS
        clips[RETURN_HEAD + all[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_return": i}

func _seek(row: float) -> void:
    row = clampf(row, 0.0, float(Bank.COUNT - 1))
    a = floori(row) * Bank.STRIDE
    b = mini(ceili(row), Bank.COUNT - 1) * Bank.STRIDE
    weight = row - floorf(row)
    landing_mix = -1.0
    return_progress = -1.0

func _stance() -> Dictionary:
    return Bank.STANCES["IAI" if stowed and combo_name() == "KHEAVY" else combo_name()]

func sample(f: float) -> void:
    _playing = {}
    _neck_keys = []
    frame = f
    lift = 0.0
    _seek(float(_stance().idle))

func sample_idle() -> void:
    _neck_keys = []
    lift = 0.0
    frame = 0.0
    var at := fposmod(rest * Bank.IDLE_FPS, float(Bank.IDLE_LENGTH))
    var first := int(_stance().idle)
    _seek(float(first) + at)
    if at > Bank.IDLE_LENGTH - 1:
        b = first * Bank.STRIDE

func sample_still(label: String) -> void:
    _neck_keys = []
    lift = 0.0
    frame = 0.0
    rest = 0.0
    _seek(float(_stance().get(label, _stance().idle)))

func sample_stage(stage: int, seconds: float) -> void:
    rest = 0.0
    var info: Dictionary = Bank.CLIPS[clip_names()[stage]]
    _playing = info
    var f := clampf(seconds * FPS, 0.0, float(info.length))
    _seek(float(info.start) + f)
    frame = 1.0 + f
    _neck_keys = NECK_SINK.get(clip_names()[stage], [])
    _neck_frame = seconds * FPS
    if str(info.get("charge", "")) == "tap":
        # 溜めの間は、少し浮いて、ゆっくり上下しながら待つ。表の終わりの姿勢で止まる
        beyond = 0.0
        var rise := smoothstep(4.0, 26.0, seconds * FPS)
        var tick := Engine.get_process_frames()
        if tick != _lift_tick:
            _lift_tick = tick
            var bob := FLOAT_BOB * sin(maxf(0.0, seconds - 26.0 / FPS) * TAU / FLOAT_SECONDS)
            lift = move_toward(lift, rise * (maxf(FLOAT_HEIGHT, _next_height(info)) + bob), 0.02)
        return
    # 接近から入る動きは浮き上がりながら始め、つながる動きは高さを保つ。次へつながない時は、戻りの前に下りる
    var up := 1.0 if not (info.from as Array).is_empty() else smoothstep(2.0, 16.0, f)
    var share := up * (1.0 - smoothstep(float(info.cancel) + 1.0, float(info.length) - 1.0, f))
    if info.has("strike"):
        var height := float((info.strike as Array)[-1])
        for i in (info.hits as Array).size():
            if f <= float(info.hits[i]) + 3.0:
                height = float(info.strike[i])
                break
        # 低い相手には、当てるまでの間だけ、足が床に着かない所まで体を下げる
        var sink := maxf(0.0, super.clearance() - 0.08) if f <= float((info.hits as Array)[-1] if not (info.hits as Array).is_empty() else 0) + 2.0 else 0.0
        _rise(share, height, STRIKE_LIFT_MAX, STRIKE_LIFT_STEP, sink)
    else:
        _rise(share)

## 溜めの次に斬る高さまで、近い相手へは溜めながら上がっておく。高い所を続けて斬る時に、溜めのたびに下りない
func _next_height(info: Dictionary) -> float:
    if goal.size.y <= 0.0:
        return 0.0
    var slash: Dictionary = Bank.CLIPS[str(((info.next as Dictionary).N as Array)[0])]
    var at := (joints["Chest"] as Node3D).global_position
    var side := Vector2(maxf(0.0, absf(at.x - goal.get_center().x) - goal.size.x * 0.5), maxf(0.0, absf(at.z - goal.get_center().z) - goal.size.z * 0.5))
    var near := 1.0 - smoothstep(FLOAT_NEAR.x, FLOAT_NEAR.y, side.length())
    return clampf(goal.get_center().y - ground - float((slash.strike as Array)[0]) - frame_offset, 0.0, STRIKE_LIFT_MAX) * near

func _rise(share: float, height := REACH_HEIGHT, most := LIFT_MAX, step := LIFT_STEP, sink := 0.0) -> void:
    var want := 0.0
    beyond = 0.0
    if goal.size.y > 0.0:
        var gap := goal.get_center().y - ground - height - frame_offset
        want = clampf(gap, -sink, most) * share
        # 的の中ほどに入っていれば傾けない
        beyond = signf(gap - want) * maxf(0.0, absf(gap - want) - goal.size.y * 0.22) * share
    # 描画1コマに1回だけ動かす
    var tick := Engine.get_process_frames()
    if tick != _lift_tick:
        _lift_tick = tick
        lift = maxf(move_toward(lift, want, step), -maxf(0.0, super.clearance() - 0.05))

func waist() -> Vector3:
    var back := Vector3.ZERO
    if bend > 0.0:
        back = _chest_side(_turn(0) * _turn(8) * _turn(16)).cross(Vector3.UP) * _flex_angle() / FLOAT_BEND * FLOAT_BEND_BACK
    return super.waist() + Vector3(drift.x * FLOAT_HIP, lift, -drift.y * FLOAT_HIP) + back

## 溜めながら飛んでいる向き(機体から見て x=右 y=前、1で最高速)。腰をその向きへ先に出し、脚、腹、胸、頭の順に遅らせる。holding は溜めの間か
func fly(way: Vector2, delta: float, holding := false) -> void:
    if not holding and bend == 0.0 and _wave == 0.0 and drift == Vector2.ZERO and trail == Vector2.ZERO and crest == Vector2.ZERO:
        return
    var moving := minf(1.0, way.length())
    var pace := 1.0 - exp(-(7.0 if holding else 16.0) * delta) # 斬り始めたら、当たりまでに元へ戻す
    _bend_lead = lerpf(_bend_lead, 1.0 if holding else 0.0, pace)
    bend = lerpf(bend, _bend_lead, 1.0 - exp(-(9.0 if holding else 30.0) * delta))
    _wave = lerpf(_wave, lerpf(0.5, 1.0, moving) if holding else 0.0, pace)
    _sway_clock += delta
    var beat := _sway_clock * TAU / FLOAT_SECONDS
    var along := way.normalized()
    var sway_now := (along.orthogonal() * FLOAT_SWAY.x * sin(beat) + along * FLOAT_SWAY.y * sin(beat * 2.0 + 0.7)) * moving
    drift = drift.lerp(way + sway_now, 1.0 - exp(-7.0 * delta))
    _trail_speed += ((way - sway_now - trail) * FLOAT_SPRING * FLOAT_SPRING - _trail_speed * 2.0 * FLOAT_DAMP * FLOAT_SPRING) * delta
    trail += _trail_speed * delta
    _hip_sway = _hip_sway.lerp(sway_now, 1.0 - exp(-7.0 * delta))
    _legs_lead = _legs_lead.lerp(way, 1.0 - exp(-7.0 * delta))
    legs = legs.lerp(_legs_lead, 1.0 - exp(-7.0 * delta))
    if not holding: # 斬る時は、胸と剣の揺れだけ先に収める
        crest = crest.lerp(Vector2.ZERO, pace)
        _crest_speed = _crest_speed.lerp(Vector2.ZERO, pace)
    _crest_speed += ((trail - crest) * FLOAT_SPRING * FLOAT_SPRING - _crest_speed * 2.0 * FLOAT_DAMP * FLOAT_SPRING) * delta
    crest += _crest_speed * delta
    nod = nod.lerp(crest, 1.0 - exp(-8.0 * delta))
    if not holding and bend < 0.002 and _wave < 0.01 and drift.length_squared() < 0.0001 and trail.length_squared() < 0.0001 and legs.length_squared() < 0.0001 and crest.length_squared() < 0.0001 and _trail_speed.length_squared() < 0.01:
        drift = Vector2.ZERO
        trail = Vector2.ZERO
        legs = Vector2.ZERO
        _legs_lead = Vector2.ZERO
        _hip_sway = Vector2.ZERO
        crest = Vector2.ZERO
        nod = Vector2.ZERO
        bend = 0.0
        _bend_lead = 0.0
        _wave = 0.0
        _trail_speed = Vector2.ZERO
        _crest_speed = Vector2.ZERO
        _sway_clock = 0.0

func _swaying() -> bool:
    return bend > 0.0 or trail != Vector2.ZERO

## 下から step 番目の部位へ遅れて届く、小さな揺れ
func _ripple(step: int) -> Quaternion:
    var beat := _sway_clock * TAU / FLOAT_SECONDS - step * FLOAT_WAVE_LATE
    return _tilt(Vector2(sin(beat), 0.6 * sin(beat * 0.5 + 0.9)), FLOAT_WAVE * _wave)

## 胸の右向き(水平)。胸の正面へ曲げる時の軸
func _chest_side(chest: Quaternion) -> Vector3:
    var side := chest * Vector3.RIGHT
    side.y = 0.0
    return side.normalized()

## 胸の正面へ足す曲げ。もとの胸の反りを見て、曲げた後の傾きをそろえる
func _flex_angle() -> float:
    var front := _turn(0) * _turn(8) * _turn(16) * Vector3.FORWARD
    return clampf(FLOAT_BEND + asin(clampf(front.y, -1.0, 1.0)), 0.0, FLOAT_BEND_MAX) * bend

func shoulder_offset(bone: Node3D) -> Vector3:
    if bone.name == &"Neck" and neck_shown and not _neck_keys.is_empty():
        return Vector3.DOWN * _neck_sink()
    # 大剣の表の164(右)・176(左)は、斬る時に肩の付け根を前へ出す量。ほかの武器の表では、176は鞘の向き
    if style() == "GREAT":
        if bone == joints.get("Shoulder_R"):
            return _lean(_scalar(164))
        if bone == joints.get("Shoulder_L"):
            return Vector3.ZERO if _left_still else Vector3.FORWARD * _scalar(176)
    return super.shoulder_offset(bone)

## 右肩の付け根を前へ出す時は、上へも持ち上げる。前へ出しただけの下がった肩は、入って見えない
func _lean(ahead: float) -> Vector3:
    return Vector3(0.0, maxf(0.0, ahead) * SHOULDER_RISE, -ahead)

func _neck_sink() -> float:
    var last: Array = _neck_keys[0]
    for key: Array in _neck_keys:
        if _neck_frame < float(key[0]):
            return lerpf(float(last[1]), float(key[1]), smoothstep(float(last[0]), float(key[0]), _neck_frame))
        last = key
    return float(last[1])

## 体の上側を、機体から見た向き way へ倒す回転
func _tilt(way: Vector2, amount: float) -> Quaternion:
    var much := way.length()
    return Quaternion.IDENTITY if much < 0.0001 else Quaternion(Vector3(-way.y, 0.0, -way.x) / much, amount * much)

## 今のコマで、標準機なら右肩がある高さ（床から）
func _standard_shoulder() -> float:
    var at := Vector3.ZERO
    var turn := Quaternion.IDENTITY
    for i in SPINE.size():
        turn = turn * rotation(Bank.JOINTS.find(SPINE[i]) * 8)
        at += turn * (STANDARD[i] as Vector3)
    if style() == "GREAT":
        at += turn * _lean(_scalar(164))
    return STANDARD_WAIST + at.y + waist().y

## 姿勢が決まった後に、攻撃の間だけ呼ぶ。shoulder は実際の右肩の高さ（床から）。前の動きとまざる出だしは見ない
func note_shoulder(shoulder: float, delta: float) -> void:
    if frame > 7.0:
        frame_offset = lerpf(frame_offset, clampf(shoulder - _standard_shoulder(), -0.6, 0.8), 1.0 - exp(-delta / 0.10))

# 足裏の高さの目安も同じだけ上げる（足元合わせで引き戻されないように）
func clearance() -> float:
    return super.clearance() + lift

func sample_return(stage: int, seconds: float) -> void:
    _neck_keys = []
    rest = 0.0
    var info: Dictionary = Bank.CLIPS[clip_names()[stage]]
    _playing = info
    var f := clampf(float(info.length) + seconds * FPS, 0.0, float(info.total))
    _seek(float(info.start) + f)
    frame = 1.0 + f
    _rise(0.0)

func rotation(column: int) -> Quaternion:
    if not _swaying() or not column in FLOAT_COLUMNS:
        return _turn(column)
    var hips := _turn(0)
    var hips_now := _tilt(trail, -FLOAT_BACK * FLOAT_PELVIS) * hips
    if column == 0:
        return hips_now.normalized()
    if column in [72, 128]:
        return (leg_trail() * _turn(column)).normalized()
    # 腹は大きく後ろへ残し、胸で構えの向きへ戻す。胸の正面への曲げは、腹と胸で半分ずつ
    var belly := hips * _turn(8)
    var chest := belly * _turn(16)
    var side := _chest_side(chest)
    var flex := _flex_angle()
    var belly_now := _ripple(1) * _tilt(trail, -FLOAT_BACK) * Quaternion(side, -flex * 0.5) * belly
    if column == 8:
        return (hips_now.inverse() * belly_now).normalized()
    var chest_now := _ripple(2) * _tilt(crest, -FLOAT_CHEST) * Quaternion(side, -flex) * chest
    if column == 16:
        return (belly_now.inverse() * chest_now).normalized()
    var neck := _turn(24)
    return ((chest_now * neck).inverse() * _ripple(3) * _tilt(nod, -FLOAT_HEAD) * chest * neck * _turn(32)).normalized()

## 溜めながら飛ぶ間に、ももへ足す回転（腰から見た向き）
func leg_trail() -> Quaternion:
    if trail == Vector2.ZERO:
        return Quaternion.IDENTITY
    var hips := _turn(0) # 腰の傾きを打ち消してから、脚の傾きだけを付ける
    return (hips.inverse() * _tilt(trail, -FLOAT_BACK * FLOAT_PELVIS).inverse() * _tilt(legs * FLOAT_LEGS + _hip_sway * FLOAT_STILL, 1.0) * hips).normalized()

func _turn(column: int) -> Quaternion:
    return _quat(a + column).slerp(_quat(b + column), weight)

func _quat(k: int) -> Quaternion:
    return Quaternion(rows.decode_s16(k), rows.decode_s16(k + 2), rows.decode_s16(k + 4), rows.decode_s16(k + 6)).normalized()

func _delta(k: int) -> Vector3:
    return Vector3(rows.decode_s16(k), rows.decode_s16(k + 2), rows.decode_s16(k + 4)) / 32767.0

func _scalar(offset: int) -> float:
    return lerpf(rows.decode_s16(a + offset), rows.decode_s16(b + offset), weight) * 0.001

# 武器を手や前腕へ付ける。柄を握る武器は、握る場所と柄の回りを表から読む
## 左肩を前へ出すと、左手が肩の近くを通る時にひじが裏返る腕（出さなくても柄に届く）
var _left_still := false
func mount(arms: String) -> void:
    _left_still = arms == "AST"
    if worn.is_empty() or style() == "BUILT":
        return
    grip = Scrap.GRIP[arms] if Scrap.has(arms) else GRIPS.get(arms, Rabbit.SETS[arms]["grip"] if Rabbit.SETS.has(arms) else RIGHT)
    grip *= BodyShape.hand(arms)
    left_grip = Scrap.LEFT_GRIP[arms] if Scrap.has(arms) else Vector3(-grip.x, grip.y, grip.z)
    var kind := style()
    if kind == "CLAW":
        claws.clock = clock
        claws.mount(arms)
        claws.fold = 0.0
        for side: String in ["R", "L"]:
            claws.curl(side, _scalar(160 if side == "R" else 162))
        return
    if kind in HELD:
        var holder: Node3D = _roots.get(worn + "R")
        if holder == null:
            return
        # 武器の原点は柄の中央か右手の握り。右手は、そこから穂先へ測った位置を握る。手首を折りすぎないよう、柄は手の中で少し傾く
        var seat := _seat()
        var held := Transform3D(seat, grip + seat * Vector3(0.0, 0.0, _scalar(160)))
        if _scalar(172) > 0.0:
            held = _left_held()
        holder.transform = held * GREAT_SEAT if kind == "GREAT" else held
        if kind == "KATANA":
            show_katana()
        return
    for side: String in ["R", "L"]:
        var holder: Node3D = _roots.get(worn + side)
        if holder == null:
            continue
        var way := 1.0 if side == "R" else -1.0
        if kind == "FIST":
            var fit: Vector2 = CUFFS.get(arms, CUFFS.WHT)
            holder.transform = Transform3D(Basis.from_scale(Vector3.ONE * fit.x), Vector3(way * (FIST * fit.x + fit.y), 0.0, 0.0))
        elif kind == "PILE" and PileSet.KIT.has(worn):
            holder.transform = Transform3D(Basis.IDENTITY, PileSet.rest_at(float(SEAT.get(arms, SEAT_DEFAULT)) * BodyShape.forearm(arms) + PileSet.lift(worn, arms) - CarrySeat.pile(arms, worn)))
        elif kind == "PILE":
            # 前腕の甲へ当て板を載せ、握り棒は右手の指の中へ合わせる
            var hand: Vector3 = (joints["Hand_R"] as Node3D).position
            var rest_at := float(SEAT.get(arms, SEAT_DEFAULT)) * BodyShape.forearm(arms) + Pile.RAIL + float(Pile.LIFT.get(arms, 0.0)) - CarrySeat.pile(arms, worn)
            holder.transform = Transform3D(Basis.IDENTITY, Vector3(hand.x - Pile.WRIST, rest_at, 0.0))
            pile.fit(hand + grip - holder.position)
        else:
            var seat := float(SEAT.get(arms, SEAT_DEFAULT)) * BodyShape.forearm(arms)
            if side == "L":
                seat = float(SEAT_LEFT.get(arms, seat))
            # 前腕の甲へ伏せて載せる。刃先は手の先へ、刃は前腕の +Z を向く
            holder.transform = Transform3D(Basis(Vector3(0, 0, -way), Vector3(0, -1, 0), Vector3(-way, 0, 0)),
                Vector3(way * ALONG, seat + RAIL, 0.0))

# 左手だけで持つ間（表の172が0より大きい）の、右手から見た武器の置き場所。174は柄の上での左手の回り
func _left_held() -> Transform3D:
    var r: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
    var l: Transform3D = joints.Shoulder_L.transform * joints.UpperArm_L.transform * joints.Forearm_L.transform * joints.Hand_L.transform
    var hilt := l.basis * _seat().inverse() * Basis(Vector3.BACK, -_scalar(174))
    return r.affine_inverse() * Transform3D(hilt, l * left_grip + hilt.z * _scalar(162))

# 右手の中での武器の向き
func _seat() -> Basis:
    return Basis(_quat(a + 184).slerp(_quat(b + 184), weight))

# 表の姿勢は標準の腕の長さなので、別の腕では柄や鞘から離れる。離れた分だけ手を寄せる
func fit_grasp(amount: float) -> void:
    var kind := style()
    if not kind in HELD or amount <= 0.0:
        return
    var hold := _scalar(166)
    if kind == "KATANA":
        # 納めた刀は左前腕に付いているので、右手だけを柄へ寄せる
        if _scalar(168) <= 0.5 and _scalar(170) > 0.001:
            var fore: Transform3D = joints.Shoulder_L.transform * joints.UpperArm_L.transform * joints.Forearm_L.transform
            var right: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
            _reach("R", fore * _case_point(SAYA_GRIP) - right.basis * grip, amount * _scalar(170))
        return
    if _scalar(172) > 0.0:
        # 左へ振り抜いた後は左手が持つ。右手は、握り直す分だけ柄へ寄せ、武器は左手に付け直す
        var held := _left_held()
        var hand: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
        var spot := hand * (held.origin - held.basis.z * _scalar(160)) - hand.basis * grip
        _reach("R", spot, amount * (1.0 - _scalar(172)))
        var holder: Node3D = _roots.get(worn + "R")
        if holder != null:
            held = _left_held()
            holder.transform = held * GREAT_SEAT if kind == "GREAT" else held
        return
    if hold <= 0.001:
        return
    var r: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
    var l: Transform3D = joints.Shoulder_L.transform * joints.UpperArm_L.transform * joints.Forearm_L.transform * joints.Hand_L.transform
    var at := r * (grip + _seat() * Vector3(0.0, 0.0, _scalar(160) - _scalar(162))) - l.basis * left_grip
    # 肩幅が広い組では左手だけで届かない。足りない分は右手ごと柄を寄せる
    var root: Vector3 = (joints.Shoulder_L.transform * joints.UpperArm_L.transform).origin
    var limit: float = (joints.Forearm_L as Node3D).position.length() + (joints.Hand_L as Node3D).position.length() - 0.004
    var short := (at - root).limit_length(limit) - (at - root)
    if short.length_squared() > 0.000001:
        var wanted := r.origin + short
        if kind == "GREAT": # 右ひじを曲げずに、腕ごと内へ回す
            var share := _swing_share()
            var pivot: Vector3 = (joints.Shoulder_R.transform * joints.UpperArm_R.transform).origin
            var raised := r.origin
            if combo_name() == "ROYAL": # 胸や前腕の太い組は、肩から腕ごと少し上げて、左の前腕を腰と腿から離す
                raised = pivot + Basis(Vector3.RIGHT, ROYAL_LIFT * share * smoothstep(0.0, 0.03, short.length())) * (r.origin - pivot)
            wanted = wanted.lerp(_swing_in(raised, r.origin + root - at, limit), share)
        _reach("R", wanted, amount * hold)
        var now: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
        at += now.origin - r.origin
    _reach("L", at, amount * hold)

const ROYAL_LIFT := deg_to_rad(8.0)
## 柄を左手へ寄せる時に、右腕を伸ばしたまま回す割合。ロイヤルは3段目だけ(1段目と2段目は、右手ごと寄せたまま)
func _swing_share() -> float:
    if combo_name() != "ROYAL":
        return 1.0
    var row := a / float(Bank.STRIDE) + weight
    for label: String in ["ROYAL_3", "ROYAL_3L", "ROYAL_3R"]:
        var info: Dictionary = Bank.CLIPS[label]
        var at := row - float(info.start)
        if at >= 0.0 and at <= float(info.total):
            return smoothstep(0.0, 14.0, at) * (1.0 - smoothstep(float(info.length), float(info.total), at))
    return 0.0

## 大剣を左手だけで持って終わった技から、右手で持つ動きへ移る間、剣を左手から右手へ渡す。
## 切り替わりのコマで持つ手を替えると、離れた右手まで剣が1コマで跳ぶ
var _in_left := Transform3D.IDENTITY
var _left_only := false
var _last_clip := ""
var _handing := false
func hand_over(clip_name: String, mix: float) -> void:
    var holder: Node3D = _roots.get(worn + "R")
    if style() != "GREAT" or holder == null:
        _left_only = false
        _handing = false
        return
    var r: Transform3D = joints.Shoulder_R.transform * joints.UpperArm_R.transform * joints.Forearm_R.transform * joints.Hand_R.transform
    var l: Transform3D = joints.Shoulder_L.transform * joints.UpperArm_L.transform * joints.Forearm_L.transform * joints.Hand_L.transform
    var left_now := _scalar(172) > 0.0
    if clip_name != _last_clip:
        _handing = _left_only and not left_now
        _last_clip = clip_name
    if left_now or mix >= 1.0:
        _handing = false
    if not _handing:
        _left_only = left_now
        _in_left = (l.affine_inverse() * r * holder.transform).orthonormalized()
        return
    var seat := _seat()
    var next := r * Transform3D(seat, grip + seat * Vector3(0.0, 0.0, _scalar(160))) * GREAT_SEAT
    var from := l * _in_left
    var share := smoothstep(0.0, 1.0, mix)
    holder.transform = r.affine_inverse() * Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(next.basis.get_rotation_quaternion(), share)), from.origin.lerp(next.origin, share) + Vector3.UP * 0.24 * sin(PI * share)) # 渡す途中で剣先が床へ入らない高さ

func offhand_grasp_weight() -> float:
    return maxf(0.0, _scalar(166)) if style() in HELD else 0.0

func exhibit(arms: String) -> void:
    sample_still("nexus")
    for label in ARM_NAMES:
        (joints[label] as Node3D).quaternion = rotation(Bank.JOINTS.find(label) * 8)
    mount(arms)

# 当たりは命中のコマで距離を見る（main.gd）。ここは位置の参考として右の線を返す
func segment() -> PackedVector3Array:
    var line := tip_lines("R")
    return PackedVector3Array([line[0], line[1]]) if line.size() >= 2 else PackedVector3Array()

## 軌跡に使う[根元, 先端]の組(世界座標)。ポールは穂先と石突の2組
func tip_lines(side: String) -> PackedVector3Array:
    var points := PackedVector3Array()
    var kind := style()
    if kind == "CLAW":
        return claws.tip_lines(side)
    if kind == "BUILT":
        for at: Vector3 in BUILT[worn][side]:
            points.append((joints[str(BUILT[worn].joint) + side] as Node3D).to_global(at))
        return points
    var holder: Node3D = _roots.get(worn + side)
    if holder == null:
        return points
    if kind == "FIST":
        var way := 1.0 if side == "R" else -1.0
        points.append(holder.to_global(Vector3(way * 0.02, 0.0, 0.0)))
        points.append(holder.to_global(Vector3(way * 0.15, 0.0, 0.0)))
        return points
    if kind == "PILE":
        for at in pile.line():
            points.append(holder.to_global(at))
        return points
    var frame_now := holder.global_transform
    if kind == "GREAT":
        frame_now = frame_now * GREAT_SEAT.affine_inverse()
    for z: float in EDGE.get(worn, [-0.2, -0.8]):
        points.append(frame_now * Vector3(0.0, 0.0, z))
    if kind == "KATANA":
        # 鞘を振る動きの軌跡
        var fore := (joints.Forearm_L as Node3D).global_transform
        points.append(fore * _case_point(SAYA_MOUTH.lerp(SAYA_TAIL, 0.40)))
        points.append(fore * _case_point(SAYA_MOUTH))
    return points

func clear_floor(floor_y: float) -> void:
    if style() in ["TWIN", "CLAW", "BUILT", "PILE"]:
        super.clear_floor(floor_y)

func _low_points(side: String) -> PackedVector3Array:
    if style() != "BUILT":
        return super._low_points(side)
    var points := PackedVector3Array()
    for at: Vector3 in BUILT[worn]["low_" + side]:
        points.append((joints[str(BUILT[worn].joint) + side] as Node3D).to_global(at))
    return points

func sway(way: Vector3, swing: Vector2) -> void:
    match style():
        "GREAT", "KATANA":
            pass # 柄や鞘を持ったまま走る
        "PILE":
            pass # 重い杭打ち機を抱えたまま走る
        "POLE":
            # 右手の1本持ちで走る。穂先が暴れないよう、右の振れを小さくする
            super.sway(way, Vector2(swing.x, swing.y * 0.35))
        _:
            super.sway(way, swing)

func curl(_side: String, _amount: float) -> void:
    pass

# 大剣の噴射。重い一撃の前後だけ出し、溜めの間は弱く灯す
func present_jets(stage: int) -> void:
    if style() == "PILE":
        pile.present(frame - 1.0, _playing.get("hits", []))
        return
    if greatsword == null or worn != HandRules.GREATSWORD:
        return
    var info: Dictionary = Bank.CLIPS[clip_names()[stage]] if stage >= 0 else {}
    var f := frame - 1.0
    var strength := 0.0
    for index in info.get("heavy", []):
        var offset := f - float((info.hits as Array)[int(index)])
        strength = maxf(strength, smoothstep(-8.0, -3.0, offset) * (1.0 - smoothstep(-1.0, 5.0, offset)))
    if (info.get("hits", []) as Array).size() > 1:
        strength = maxf(strength, smoothstep(float(info.hits[0]) - 8.0, float(info.hits[0]) - 3.0, f) * (1.0 - smoothstep(float(info.hits[-1]) + 4.0, float(info.hits[-1]) + 14.0, f)))
    if str(info.get("charge", "")) == "tap":
        strength = 0.12 + 0.12 * charge_level + 0.03 * sin(Time.get_ticks_msec() * 0.03)
    elif info.has("levels"):
        strength = 0.12 + 0.10 * (info.levels as Array).filter(func(x: float) -> bool: return f >= x).size() + 0.03 * sin(f * 1.9)
    greatsword.show_jets(strength, 1.22 if (info.get("hits", []) as Array).size() > 1 else 1.0)

## 格闘腕の拳のエネルギー。攻撃のコマに合わせて、殴る側だけ大きくなる
func present_energy(arms: String, clip: String, guard: bool, delta: float) -> void:
    if energy.joints.is_empty():
        energy.bind(joints)
    energy.present(arms, guard, clip_info(clip) if clip.begins_with(STRIKE_HEAD) else {}, frame - 1.0, delta)

func stop_jets() -> void:
    if greatsword != null:
        greatsword.stop_jets()

# ---- 展示
## 部品ごとの置き場所(展示の座標：右+X、上+Y、手前+Z)。部品は動かさない。rack は棚へ寝かせる並べ方
static func arrange(pieces: Array, set_id: String, rack := false) -> Dictionary:
    var result := {}
    var kind := str(ARMS.get(set_id, ""))
    for piece: MeshInstance3D in pieces:
        var left := String(piece.get_parent().name).ends_with("_L")
        var way := -1.0 if left else 1.0
        if kind == "FIST":
            # 拳を上、手の甲を手前にして、左右を並べる
            var turn := Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT) if left else Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
            var box := Transform3D(turn, Vector3.ZERO) * piece.get_aabb()
            var shift := PAIR_GAP * 0.5 - box.position.x if way > 0.0 else -PAIR_GAP * 0.5 - box.end.x
            result[piece] = Transform3D(turn, Vector3(shift, -box.get_center().y, 0.0))
            continue
        if kind == "PILE":
            # 杭を右上（棚では右）へ向け、装甲の側面を手前にする
            var show := Basis(Vector3.BACK, 0.0 if rack else deg_to_rad(28.0)) * Basis(Vector3.RIGHT, PI * 0.5)
            result[piece] = Transform3D(show, show * (PileSet.MIDDLE if PileSet.KIT.has(set_id) else Vector3(-0.17, 0.0, 0.03))) * piece.transform
            continue
        # 刃先は -Z、刃は +X、面は +Y を向いている
        var turn := Basis(Vector3.RIGHT, PI * 0.5)
        if rack:
            turn = Basis(Vector3.BACK, -PI * 0.5) * turn
            result[piece] = Transform3D(turn, Vector3(0.0, 0.11 * way, 0.0) if kind == "TWIN" else Vector3.ZERO)
        elif kind == "TWIN":
            result[piece] = Transform3D(Basis(Vector3.BACK, deg_to_rad(-14.0 * way)) * turn, Vector3(0.20 * way, -0.30, 0.0))
        else:
            result[piece] = Transform3D(Basis(Vector3.BACK, deg_to_rad(-45.0)) * turn, Vector3.ZERO)
    return result

## 一覧と装備画面の単体表示。次に mount() を呼ぶと手へ戻る
func present_pair(table: Transform3D) -> void:
    if style() == "CLAW":
        claws.wear(worn)
        claws.present_pair(table)
        return
    var shown: Array = []
    for side: String in ["R", "L"]:
        if _roots.has(worn + side):
            shown.append_array((_roots[worn + side] as Node3D).find_children("*", "MeshInstance3D", false, false))
    var places := arrange(shown, worn)
    for piece: MeshInstance3D in places:
        piece.get_parent_node_3d().global_transform = table * (places[piece] as Transform3D)
