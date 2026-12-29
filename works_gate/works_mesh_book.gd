extends Resource
## 関節ごとに1枚へまとめた形の一覧。何番目の形を、どの関節に置くか。輪郭線用の軽い形は ink。外れて飛ぶ板だけは、1枚ずつの物も各メッシュの meta(sera_id_mesh)に入っている。
@export var names: PackedStringArray = []
@export var joints: PackedStringArray = []
@export var parts: PackedInt32Array = []
@export var infos: Array = []
@export var meshes: Array[ArrayMesh] = []
@export var ink: ArrayMesh            # 輪郭線用に、全部の関節を1枚にまとめた形(works_ink.gd)。UV = (部品の番号, 関節の番号)
@export var meta: Dictionary = {}
