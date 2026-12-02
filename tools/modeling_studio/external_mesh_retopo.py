"""V5 guarded low-poly QuadriFlow candidates on closed V4 surface islands."""
import json, sys, math
from pathlib import Path
from collections import defaultdict
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh, sha
from external_mesh_repair import edges, diagnosis
from external_mesh_sheet_repair import groups, connect, normal

def compact(v,polys):
    ids=sorted({i for p in polys for i in p}); remap={i:j for j,i in enumerate(ids)}
    return [v[i].copy() for i in ids], [[remap[i] for i in p] for p in polys]

def islands(polys):
    adj=defaultdict(set)
    for fs in edges(polys).values():
        for i,_ in fs[1:]:connect(adj,fs[0][0],i)
    return list(groups(adj,range(len(polys))))

def extent(v):
    return Vector([max(p[k] for p in v)-min(p[k] for p in v) for k in range(3)]).length

def samples(v,p):
    yield from v
    for face in p:
        yield sum((v[i] for i in face),Vector((0,0,0)))/len(face)
    for a,b in edges(p):yield (v[a]+v[b])*.5

def surface_error(v,p,w,q):
    t=BVHTree.FromPolygons(w,q)
    vals=[]
    for x in samples(v,p):
        hit=t.find_nearest(x)
        if hit[0] is None:raise ValueError("empty surface")
        vals.append(hit[3])
    return max(vals),math.sqrt(sum(x*x for x in vals)/len(vals))

def features(v,p,step):
    normals=[normal(v,f) for f in p];out=[]
    for (a,b),fs in edges(p).items():
        if len(fs)!=2 or normals[fs[0][0]].dot(normals[fs[1][0]])<math.cos(math.radians(35)):
            n=max(1,math.ceil((v[b]-v[a]).length/step))
            if n>4096:raise ValueError("feature sampling limit")
            out.extend(v[a].lerp(v[b],i/n) for i in range(n+1))
            if len(out)>300000:raise ValueError("feature sampling budget")
    return out

def feature_error(a,b):
    if not a and not b:return 0.0
    if not a or not b:return None
    tree=KDTree(len(b))
    for i,x in enumerate(b):tree.insert(x,i)
    tree.balance()
    return max(tree.find(x)[2] for x in a)

def closed(p):
    return all(len(fs)==2 and fs[0][1]!=fs[1][1] for fs in edges(p).values())

def volume(v,p):
    c=v[0]
    return sum((v[f[0]]-c).dot((v[f[i]]-c).cross(v[f[i+1]]-c))/6 for f in p for i in range(1,len(f)-1))

def evaluate(v,p,w,q,tol,budget):
    d={"candidate_faces":len(q),"candidate_vertices":len(w),"target_face_ceiling":budget}
    if not q or not w:return d,"empty"
    if any(len(f)!=4 or len(set(f))!=4 for f in q):return d,"not_all_quad"
    if not closed(q) or len(islands(q))!=1:return d,"not_single_closed_oriented_island"
    if len(w)-len(edges(q))+len(q)!=len(v)-len(edges(p))+len(p):return d,"euler_changed"
    if len(q)*2>=sum(len(f)-2 for f in p) or len(q)>budget:return d,"triangle_budget_not_reduced"
    if any(not all(math.isfinite(k) for k in x) for x in w):return d,"nonfinite"
    if any(normal(w,f).length==0 for f in q):return d,"degenerate"
    vol0=volume(v,p);vol1=volume(w,q)
    if vol0<=0 or vol1<=0 or abs(vol1-vol0)>vol0*.03:return d,"volume_or_orientation_changed"
    e0,r0=surface_error(v,p,w,q); e1,r1=surface_error(w,q,v,p)
    d.update({"source_to_candidate_max":e0,"candidate_to_source_max":e1,"source_to_candidate_rms":r0,"candidate_to_source_rms":r1,"tolerance":tol,"relative_volume_change":abs(vol1-vol0)/vol0})
    if max(e0,e1)>tol:return d,"surface_error"
    a=features(v,p,tol*.25);b=features(w,q,tol*.25)
    f0=feature_error(a,b);f1=feature_error(b,a);d.update({"feature_source_to_candidate":f0,"feature_candidate_to_source":f1,"feature_angle_deg":35})
    if f0 is None or f1 is None or max(f0,f1)>tol:return d,"sharp_feature_error"
    return d,"candidate_retained"

def run_island(v,p,global_extent,name):
    diag=extent(v);before=sum(len(f)-2 for f in p)
    report={"source_faces":len(p),"source_triangles_equiv":before,"source_vertices":len(v)}
    if not closed(p) or len(p)<24 or all(len(f)==4 for f in p) or diag<=0 or volume(v,p)<=0:
        return v,p,dict(report,status="preserved_ineligible")
    budget=max(12,int(before*.40));tol=min(diag*.005,global_extent*.001)
    obj=make_mesh(name,[list(x) for x in v],p)
    try:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True);bpy.context.view_layer.objects.active=obj
        result=bpy.ops.object.quadriflow_remesh(use_mesh_symmetry=False,use_preserve_sharp=True,use_preserve_boundary=True,preserve_attributes=False,smooth_normals=False,mode="FACES",target_faces=budget,seed=0)
        if "FINISHED" not in result:return v,p,dict(report,status="operator_cancelled")
        w=[Vector((x.co.x,x.co.z,-x.co.y)) for x in obj.data.vertices]
        q=[list(f.vertices) for f in obj.data.polygons]
        used={i for f in q for i in f}
        if len(used)!=len(w):return v,p,dict(report,status="unused_vertices")
        metrics,status=evaluate(v,p,w,q,tol,budget)
        report.update(metrics,status=status)
        return (w,q,report) if status=="candidate_retained" else (v,p,report)
    except Exception as exc:
        return v,p,dict(report,status="candidate_error",reason=str(exc)[:400])
    finally:
        bpy.data.objects.remove(obj,do_unlink=True)

def build(source,plan,prior,out):
    d=json.loads(plan.read_text());r=json.loads(prior.read_text())
    if d["source_sha256"]!=sha(source) or r["source_sha256"]!=sha(source) or r["plan_sha256"]!=sha(plan) or r["format"]!="SERA_EXTERNAL_SHEET_REPAIR_V4" or r["registration"]!="blocked":raise ValueError("provenance")
    v0=[Vector(x) for x in d["vertices"]];scale=extent(v0)
    expected={p["name"]:p["source_faces"] for p in d["parts"]}
    if len(r["parts"])!=len(expected) or {p["name"] for p in r["parts"]}!=set(expected):raise ValueError("part coverage")
    out.mkdir(parents=True,exist_ok=False);bpy.ops.wm.read_factory_settings(use_empty=True);reports=[]
    for p in r["parts"]:
        origin=p["vertex_origin"];v=[v0[i] for i in origin];polys=p["polygons"];links=p["lineage"]
        if len(polys)!=len(links) or sorted(i for a in links for i in a)!=sorted(expected[p["name"]]):raise ValueError("lineage")
        if any(set(origin[i] for i in f)!={j for k in a for j in d["triangles"][k]} for f,a in zip(polys,links)):raise ValueError("vertex lineage")
        w=[];q=[];details=[]
        for idx,ids in enumerate(islands(polys)):
            a,b=compact(v,[polys[i] for i in ids])
            c,e,report=run_island(a,b,scale,"_work_"+p["name"]+"_"+str(idx))
            # Do not merge coincident indices across distinct original surface islands.
            offset=len(w);w.extend(c);q.extend([[i+offset for i in f] for f in e])
            report["source_polygon_ids"]=ids
            report["original_face_ids"]=[j for i in ids for j in links[i]]
            report["candidate_polygon_range"]=[len(q)-len(e),len(q)]
            details.append(report)
        make_mesh(p["name"],w,q)
        before=diagnosis(polys);after=diagnosis(q)
        if len(after["nonmanifold_edges"])>len(before["nonmanifold_edges"]) or len(after["boundary_edges"])!=len(before["boundary_edges"]) or len(after["winding_conflicts"])>len(before["winding_conflicts"]):raise ValueError("part topology regression")
        reports.append({"name":p["name"],"before":before,"after":after,"islands":details})
    blend=out/"retopo_candidate.blend";glb=out/"retopo_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend));bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB")
    (out/"retopo_report.json").write_text(json.dumps({"format":"SERA_EXTERNAL_RETOPO_V5","registration":"blocked","source_sha256":sha(source),"plan_sha256":sha(plan),"prior_sha256":sha(prior),"parts":reports,"blend_sha256":sha(blend),"glb_sha256":sha(glb),"limits":{"target_quad_ratio_to_triangles":.40,"island_relative_surface_tolerance":.005,"whole_relative_surface_tolerance":.001,"relative_volume_change":.03,"sharp_angle_deg":35},"limitations":["Open or defective islands retained unchanged","Sampled error, not exact Hausdorff or self-intersection proof","Sharp features approximated by sampled edge distances","Island lineage only for rebuilt topology; no per-face correspondence","No material, connector, rig, native render or official approval"]},indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))
