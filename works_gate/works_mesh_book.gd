extends Resource
## 機体1体分の形の一覧。どの部品を、どの関節に置くか。
## 同じ塗りで描ける部品は groups に1枚ずつまとめてある。頂点の CUSTOM0 に「まとまりの中の何番目の部品か ×2048」を足してあり、
## 置き場所は works_ink.gd が毎コマ表で渡す(works_machine_join.gdshader)。先頭の部品から順に、groups[0] の分、groups[1] の分…と並び、
## 残りが、硝子の奥まで描くので1枚ずつ描く部品。
@export var names: PackedStringArray = []
@export var joints: PackedStringArray = []
@export var parts: PackedInt32Array = []        # 輪郭線の番号をいくつ使うか
@export var first: PackedInt32Array = []        # その番号の始まり
@export var infos: Array = []
@export var boxes: Array[AABB] = []             # 関節の座標での箱
@export var meshes: Array[ArrayMesh] = []       # 1枚ずつ描く部品と、脚が壊れると外れて飛ぶ板だけ。ほかは null。板は輪郭線の形も meta(sera_id_mesh)に持つ
@export var group_names: PackedStringArray = []
@export var group_sizes: PackedInt32Array = []  # まとめた部品の数
@export var groups: Array[ArrayMesh] = []
@export var ink: ArrayMesh            # 輪郭線用に、全部の部品を1枚にまとめた形(works_ink.gd)。UV = (輪郭線の番号, 何番目の部品か)
@export var meta: Dictionary = {}
