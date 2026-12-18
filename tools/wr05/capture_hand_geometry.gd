extends SceneTree
const Rig=preload("res://scripts/sera_rig.gd")
func _initialize()->void:call_deferred("capture")
func capture()->void:
    var world:=Node3D.new();root.add_child(world)
    var rig:=Rig.new();world.add_child(rig);rig.set_process(false)
    var out:Dictionary={}
    for set_id in rig.equipment_handler.available:
        var mlist:Array=[]
        for m:MeshInstance3D in rig.equipment_handler.available[set_id].get("arms",[]):
            if m.mesh==null:continue
            if not str(m.get_parent().name).contains("Hand_") and not str(m.name).contains("Hand_"):continue
            var surfs:Array=[]
            for i in m.mesh.get_surface_count():
                var arr:Array=m.mesh.surface_get_arrays(i)
                var vs:Array=[]
                for v:Vector3 in arr[Mesh.ARRAY_VERTEX]:vs.append([v.x,v.y,v.z])
                var indices:Array=[]
                if arr[Mesh.ARRAY_INDEX]!=null:indices=Array(arr[Mesh.ARRAY_INDEX])
                surfs.append({"v":vs,"i":indices})
            mlist.append({"name":str(m.name),"parent":str(m.get_parent().name),"pos":[m.position.x,m.position.y,m.position.z],"surfs":surfs})
        out[set_id]=mlist
    var file:=FileAccess.open("user://wr05_hand_geometry.json",FileAccess.WRITE);file.store_string(JSON.stringify(out));file.close()
    world.free();quit()
