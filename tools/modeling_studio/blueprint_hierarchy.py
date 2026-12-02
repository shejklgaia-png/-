"""Approved rest-space hierarchy for V5.4.1. No automatic joint guesses."""
import math
from quad_authoring import require

def vec(v):
    require(isinstance(v,list) and len(v)==3 and all(type(x) in (int,float) and math.isfinite(x) for x in v),"finite XYZ")
    return v

def plan(g):
    h=g.get("hierarchy")
    if h is None: return None
    require(h["format"]=="SERA_BLUEPRINT_HIERARCHY_V1","hierarchy format")
    nodes=h["pivots"]; parents=h["part_parents"]
    require(isinstance(nodes,dict) and nodes and not set(nodes)&set(g["parts"]),"pivot IDs conflict")
    require(set(parents)==set(g["parts"]) and set(parents.values())<=set(nodes),"every mesh needs explicit pivot")
    for n,p in nodes.items():
        require(isinstance(n,str) and n and len(n.encode())<=63,"pivot name")
        vec(p["center_m"])
        require(p["parent"] is None or p["parent"] in nodes,"unknown parent")
    require(sum(p["parent"] is None for p in nodes.values())==1,"one root required")
    order=[]
    while len(order)<len(nodes):
        next_nodes=[n for n,p in nodes.items() if n not in order and (p["parent"] is None or p["parent"] in order)]
        require(next_nodes,"hierarchy cycle")
        order.extend(next_nodes)
    for s in h.get("motion_sweeps",[]):
        require(s["node"] in nodes and nodes[s["node"]]["parent"] is not None,"invalid motion node")
        require(math.hypot(*vec(s["axis"]))>1e-8,"motion axis")
        require(len(s["degrees"])==2 and all(type(v) in (int,float) and math.isfinite(v) for v in s["degrees"]),"motion limits")
        require(type(s.get("samples",13)) is int and 2<=s.get("samples",13)<=121,"motion samples")
    return order

def attach(g, objects):
    order=plan(g)
    if order is None: return []
    import bpy
    from mathutils import Matrix, Vector
    h=g["hierarchy"]; nodes={o.name:o for o in objects}; pivots={}
    require(set(nodes)==set(h["part_parents"]),"hierarchy mesh inventory differs")
    for name in order:
        p=h["pivots"][name]; parent=p["parent"]
        obj=bpy.data.objects.new(name,None)
        bpy.context.collection.objects.link(obj)
        require(obj.name==name,"pivot name collision")
        center=Vector(p["center_m"])
        if parent is not None:
            obj.parent=pivots[parent]
            center-=Vector(h["pivots"][parent]["center_m"])
        obj.location=center
        obj.empty_display_type="PLAIN_AXES"
        pivots[name]=obj
    bpy.context.view_layer.update()
    for name,obj in nodes.items():
        require(obj.type=="MESH","expected mesh")
        before=obj.matrix_world.copy()
        parent=pivots[h["part_parents"][name]]
        obj.parent=parent
        # Keep authoring mesh vertices in original shared coordinates; parent
        # inverse cancels the rest pivot transform, so motion is around its center.
        obj.matrix_parent_inverse=parent.matrix_world.inverted()
        obj.matrix_basis=before
    bpy.context.view_layer.update()
    return list(pivots.values())

def verify(g,objects,pivots):
    order=plan(g)
    if order is None: return None
    h=g["hierarchy"]; pn={o.name:o for o in pivots}; mn={o.name:o for o in objects}
    require(set(pn)==set(order) and set(mn)==set(h["part_parents"]),"actual hierarchy inventory")
    rows={}
    for n in order:
        obj=pn[n]; p=h["pivots"][n]
        actual=list(obj.matrix_world.translation)
        require((obj.parent.name if obj.parent else None)==p["parent"],"actual pivot parent")
        error=math.dist(actual,p["center_m"])
        require(error<=1e-6,"pivot rest position drift")
        rows[n]={"center_m":actual,"parent":p["parent"],"error_m":error}
    for n,obj in mn.items():
        require(obj.parent is pn[h["part_parents"][n]],"actual mesh parent")
    return {"format":"SERA_BLUEPRINT_HIERARCHY_V1","passed":True,"pivots":rows,"part_parents":h["part_parents"],
            "motion_sweeps":h.get("motion_sweeps",[]),"limits":"Rest hierarchy only; sampled motion/collision remains separate."}
