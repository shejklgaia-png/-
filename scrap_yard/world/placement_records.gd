extends RefCounted
## Separate from SeraSave and the global developer preview store. User confirms a local
## canonical layout for this yard only. Publishing new defaults for all devices is separate.
const SCENE := "res://scrap_yard/world/scrapyard_placement.tscn"
const PATH := "user://scrapyard_layout_v1.json"
const IDS := ["NEXUS","LABO","STORAGE"]
const MODULES := {"NEXUS":"SERA_Nexus_Equivalent","LABO":"SERA_Labo_Equivalent","STORAGE":"SERA_Scrap_Storage"}
static func capture(nodes:Dictionary)->Dictionary:
    var out:Dictionary={}
    for id:String in IDS:
        var n:Node3D = nodes[id]
        out[id]={"model_id":id,"module_id":MODULES[id],"position":[n.global_position.x,n.global_position.y,n.global_position.z],"yaw_rad":n.global_rotation.y,"rotation_deg":[0.,rad_to_deg(n.global_rotation.y),0.],"space":"global"}
    return out

static func valid(rows:Dictionary)->bool:
    if rows.size()!=IDS.size():return false
    for id:String in IDS:
        var r:Variant=rows.get(id)
        if not r is Dictionary or r.get("module_id")!=MODULES[id] or r.get("model_id")!=id or r.get("space")!="global":return false
        for k:String in ["position","rotation_deg"]:
            if not r.get(k) is Array or r[k].size()!=3:return false
            for v:Variant in r[k]:
                if not (v is int or v is float) or not is_finite(float(v)):return false
        if not (r.get("yaw_rad") is float or r.get("yaw_rad") is int) or not is_finite(float(r.yaw_rad)):return false
        if absf(float(r.rotation_deg[1])-rad_to_deg(float(r.yaw_rad)))>.001:return false
        if absf(float(r.rotation_deg[0]))>.001 or absf(float(r.rotation_deg[2]))>.001:return false
    return true

static func read_committed()->Dictionary:
    if not FileAccess.file_exists(PATH):return {}
    var f:=FileAccess.open(PATH,FileAccess.READ)
    if f==null or f.get_length()>40000:return {}
    var decoded:Variant=JSON.parse_string(f.get_as_text())
    if not decoded is Dictionary or decoded.get("schema")!=1 or decoded.get("scene")!=SCENE or decoded.get("status")!="committed":return {}
    var rows:Variant=decoded.get("records")
    return rows if rows is Dictionary and valid(rows) else {}

static func write_committed(rows:Dictionary)->bool:
    if not valid(rows):return false
    var f:=FileAccess.open(PATH+".tmp",FileAccess.WRITE)
    if f==null:return false
    f.store_string(JSON.stringify({"schema":1,"scene":SCENE,"space":"global","status":"committed","records":rows},"\t",true,true))
    f.flush()
    var err:=f.get_error()
    f.close()
    return err==OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH+".tmp"),ProjectSettings.globalize_path(PATH))==OK

static func export_text(rows:Dictionary,committed:bool)->String:
    var lines:=PackedStringArray(["SCRAPYARD_CANONICAL_PLACEMENT","scene="+SCENE,"space=global","status="+("committed" if committed else "preview_not_committed")])
    for id:String in IDS:
        var r:Dictionary=rows[id]
        lines.append_array(["","model_id="+id,"module_id="+str(r.module_id),"position=(%.3f, %.3f, %.3f)"%r.position,"rotation_deg=(%.3f, %.3f, %.3f)"%r.rotation_deg])
    return "\n".join(lines)
