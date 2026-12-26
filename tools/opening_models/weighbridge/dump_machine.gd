extends SceneTree
func _initialize()->void: run.call_deferred()
func run()->void:
    var a:=OS.get_cmdline_user_args()
    var host:=Node3D.new(); root.add_child(host)
    await process_frame
    RenderingServer.render_loop_enabled=false
    var d=load("res://opening/cinema/director.gd").new(); host.add_child(d)
    d.setup({"muted":true}); d.editing=true
    var out:=[]
    for t:float in [50.75,51.0,51.2,53.0,57.0]:
        d._sample(t,false,false)
        var m:Node3D=d.cast.salvage
        print("Z ",t," ",m.global_position," ",m.global_basis.get_euler())
        for part in m.find_children("*","MeshInstance3D",true,false):
            if not part.is_visible_in_tree():continue
            var rel:Transform3D=m.global_transform.affine_inverse()*part.global_transform
            var row:=[t,str(m.get_path_to(part)),rel.basis.x.x,rel.basis.x.y,rel.basis.x.z,rel.basis.y.x,rel.basis.y.y,rel.basis.y.z,rel.basis.z.x,rel.basis.z.y,rel.basis.z.z,rel.origin.x,rel.origin.y,rel.origin.z]
            if t==50.75:
                var v:=[];
                for s in part.mesh.get_surface_count():
                    var ar:Array=part.mesh.surface_get_arrays(s)
                    var idx:=[]
                    var p:PackedVector3Array=ar[0]
                    var ix=ar[12] if ar[12]!=null else range(p.size())
                    for i in ix:v.append_array([snappedf(p[i].x,.001),snappedf(p[i].y,.001),snappedf(p[i].z,.001)])
                row.append(v)
            out.append(row)
    var f:=FileAccess.open(a[0],FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
    print("DONE ",out.size()); quit()
