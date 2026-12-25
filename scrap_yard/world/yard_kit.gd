extends RefCounted
## Starter base assets. The buildings and the wreck field are baked by
## tools/starter_yard from the original facilities; node names and entry marks
## are the original ones, since the placement store, the pins and the rain
## shelter address them by name.
const FACILITIES := "res://scrap_yard/world/starter_facilities.scn"
const FIELD := "res://scrap_yard/world/starter_field.scn"


static func facilities() -> Node3D:
    return (load(FACILITIES) as PackedScene).instantiate() as Node3D


static func field() -> Node3D:
    return (load(FIELD) as PackedScene).instantiate() as Node3D
