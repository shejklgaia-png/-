extends Resource
## 関節ごとに1枚へまとめた形の一覧。何番目の形を、どの関節に置くか。輪郭線用の軽い形は、各メッシュの meta(sera_id_mesh)に入っている。
@export var names: PackedStringArray = []
@export var joints: PackedStringArray = []
@export var parts: PackedInt32Array = []
@export var infos: Array = []
@export var meshes: Array[ArrayMesh] = []
@export var meta: Dictionary = {}
