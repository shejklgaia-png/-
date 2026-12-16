## Film assets with a fallback must not try to open an orphaned import
## cache on first launch. Packed exports may only expose remapped resources.
extends RefCounted

static func has_scene(path:String)->bool:
    if not ResourceLoader.exists(path,"PackedScene"):return false
    var metadata:=path+".import"
    if FileAccess.file_exists(metadata):
        var record:=ConfigFile.new()
        if record.load(metadata)==OK:
            var target:=str(record.get_value("remap","path",""))
            if target.begins_with("res://.godot/imported/") and not FileAccess.file_exists(target):
                return false
    return true
