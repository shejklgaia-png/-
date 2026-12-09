"""Modesta retopo candidate tool. Run in Blender background; never overwrites source."""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path
from collections import Counter
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def mesh(name):
    obj = bpy.data.objects.get(name)
    if obj is None or obj.type != "MESH":
        raise ValueError("Explicit mesh object required: " + name)
    if obj.mode != "OBJECT" or obj.modifiers or obj.data.shape_keys:
        raise ValueError("Use an explicit static geometry reference; modifiers/shape keys unsupported")
    return obj

def stats(bm):
    bm.verts.index_update()
    bm.edges.index_update()
    bm.faces.index_update()
    bm.normal_update()
    return dict(vertices=len(bm.verts), edges=len(bm.edges), faces=len(bm.faces),
                face_sizes=dict(Counter(len(f.verts) for f in bm.faces)),
                boundary_edges=sum(e.is_boundary for e in bm.edges),
                nonmanifold_edges=sum(not e.is_manifold and not e.is_boundary for e in bm.edges),
                loose_vertices=sum(not v.link_edges for v in bm.verts),
                degenerate_faces=sum(f.calc_area() <= 1e-12 for f in bm.faces),
                inconsistent_edges=sum(e.is_manifold and not e.is_contiguous for e in bm.edges))

def uv_continuous(bm, edge):
    if not edge.is_manifold or not edge.is_contiguous:
        return False
    f,g=edge.link_faces
    for layer in bm.loops.layers.uv.values():
        for v in edge.verts:
            a=next(l for l in f.loops if l.vert==v)
            b=next(l for l in g.loops if l.vert==v)
            if (a[layer].uv-b[layer].uv).length>1e-7:
                return False
    return True

def report(bm):
    bm.faces.index_update()
    bm.edges.index_update()
    return dict(stats=stats(bm), triangles=[dict(face=tri[0].face.index,xyz=[list(l.vert.co) for l in tri]) for tri in bm.calc_loop_triangles()], faces=[
        dict(id=f.index, vertices=[v.index for v in f.verts],
             xyz=[list(v.co) for v in f.verts], normal=list(f.normal),
             area=f.calc_area(), material=f.material_index)
        for f in bm.faces], edges=[
        dict(id=e.index, vertices=[v.index for v in e.verts],
             faces=[f.index for f in e.link_faces],
             angle_deg=math.degrees(e.calc_face_angle(0.0)) if e.is_manifold else None,
             seam=e.seam, sharp=not e.smooth, uv_continuous=uv_continuous(bm,e))
        for e in bm.edges])

def from_obj(obj):
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    bm.normal_update()
    return bm

def surface(bm, matrix):
    bm.verts.index_update()
    verts=[matrix @ v.co for v in bm.verts]
    faces=[[v.index for v in f.verts] for f in bm.faces]
    if not verts or not faces:
        raise ValueError("Empty surface")
    tree=BVHTree.FromPolygons(verts, faces, all_triangles=False)
    samples=list(verts)
    for f in faces:
        pts=[verts[i] for i in f]
        samples.append(sum(pts, Vector((0,0,0)))/len(pts))
        samples.extend((a+b)*0.5 for a,b in zip(pts,pts[1:]+pts[:1]))
    return tree, samples, verts

def deviation(a,b,matrix_a,matrix_b):
    ta,sa,va=surface(a,matrix_a)
    tb,sb,vb=surface(b,matrix_b)
    def measure(samples, tree):
        ds=[]
        for p in samples:
            hit=tree.find_nearest(p)
            if hit[0] is None:
                raise ValueError("Nearest surface unavailable")
            ds.append(hit[3])
        return dict(max=max(ds), rms=math.sqrt(sum(d*d for d in ds)/len(ds)), samples=len(ds))
    extent=Vector([max(v[i] for v in va)-min(v[i] for v in va) for i in range(3)]).length
    if extent <= 0:
        raise ValueError("Zero reference extent")
    ab,ba=measure(sa,tb),measure(sb,ta)
    return dict(reference_to_candidate=ab,candidate_to_reference=ba,
                normalized_max=max(ab["max"],ba["max"])/extent,
                bounds_diagonal=extent, method="vertices, edge midpoints, face centers; not exact Hausdorff")

def join_pairs(bm, pairs, max_angle):
    """Only explicitly selected, disjoint pairs. Never cross UV/material/crease borders."""
    bm.faces.ensure_lookup_table()
    source=list(bm.faces)
    used=set()
    edits=[]
    for pair in pairs:
        if len(pair)!=2 or any(type(i) is not int or i<0 or i>=len(source) for i in pair):
            raise ValueError("Invalid face ID pair")
        a,b=pair
        if a==b or a in used or b in used:
            raise ValueError("Pairs must be disjoint")
        f,g=source[a],source[b]
        shared=set(f.edges)&set(g.edges)
        if len(f.verts)!=3 or len(g.verts)!=3 or len(shared)!=1:
            raise ValueError("Not adjacent triangles")
        e=next(iter(shared))
        if not e.is_manifold or not e.is_contiguous or e.seam or not e.smooth or f.material_index!=g.material_index:
            raise ValueError("Protected edge or material boundary")
        if f.normal.angle(g.normal)>math.radians(max_angle):
            raise ValueError("Feature angle exceeded")
        for uv in bm.loops.layers.uv.values():
            for v in e.verts:
                la=next(l for l in f.loops if l.vert==v)
                lb=next(l for l in g.loops if l.vert==v)
                if (la[uv].uv-lb[uv].uv).length>1e-7:
                    raise ValueError("UV discontinuity")
        used.update(pair)
        edits.append((e,f,g))
    for e,f,g in edits:
        old_verts=set(f.verts)|set(g.verts)
        bmesh.ops.dissolve_edges(bm, edges=[e], use_verts=False, use_face_split=False)
        merged=[h for h in bm.faces if len(h.verts)==4 and set(h.verts)==old_verts]
        if len(merged)!=1:
            raise ValueError("Expected exactly one quad")
        h=merged[0]
        h.normal_update()
        # Reject concave or collapsed corners.
        for l in h.loops:
            a=l.vert.co-l.link_loop_prev.vert.co
            b=l.link_loop_next.vert.co-l.vert.co
            if a.cross(b).dot(h.normal)<=1e-12:
                raise ValueError("Non-convex or degenerate quad")

def main():
    p=argparse.ArgumentParser()
    p.add_argument("source",type=Path)
    p.add_argument("object")
    p.add_argument("output",type=Path)
    p.add_argument("--pairs",type=Path)
    p.add_argument("--patch",type=Path)
    p.add_argument("--candidate-object")
    p.add_argument("--max-angle",type=float,default=3.0)
    p.add_argument("--max-error",type=float,default=0.001)
    args=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    if args.source.suffix.lower()!=".blend" or not args.source.is_file():
        raise ValueError("Source must be an existing BLEND")
    if not 0<=args.max_angle<=30 or not 0<args.max_error<=0.05:
        raise ValueError("Invalid thresholds")
    if sum(bool(x) for x in (args.pairs,args.patch,args.candidate_object))>1:
        raise ValueError("Choose local edit or comparison")
    args.output.mkdir(parents=True,exist_ok=False)
    digest=sha(args.source)
    bpy.ops.wm.open_mainfile(filepath=str(args.source.resolve()),load_ui=False,use_scripts=False)
    obj=mesh(args.object)
    original=from_obj(obj)
    result=dict(format="SERA_RETOPO_AGENT_V1",source_sha256=digest,object=obj.name,
                approved=False,reference=report(original),reference_matrix=[list(row) for row in obj.matrix_world])
    def save_report():
        (args.output/"report.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf-8")
    try:
        if not args.pairs and not args.patch and not args.candidate_object:
            result["status"]="inspected"
            return
        if args.pairs or args.patch:
            plan=json.loads((args.pairs or args.patch).read_text(encoding="utf-8"))
            if plan["source_sha256"]!=digest or plan["object"]!=obj.name:
                raise ValueError("Plan is not bound to this source and object")
            candidate=original.copy()
            if args.patch:
                sys.path.insert(0,str(Path(__file__).resolve().parent))
                from patch_edit import rebuild
                rebuild(candidate,plan)
            else:
                join_pairs(candidate,plan["pairs"],args.max_angle)
            matrix=obj.matrix_world
        else:
            other=mesh(args.candidate_object)
            candidate=from_obj(other)
            matrix=other.matrix_world
        result["candidate"]=report(candidate)
        result["candidate_matrix"]=[list(row) for row in matrix]
        result["deviation"]=deviation(original,candidate,obj.matrix_world,matrix)
        before,after=result["reference"]["stats"],result["candidate"]["stats"]
        failures=[]
        if set(after["face_sizes"])!={4}: failures.append("non_quad_faces")
        for key in ("nonmanifold_edges","loose_vertices","degenerate_faces","inconsistent_edges"):
            if after[key]: failures.append(key)
        if before["boundary_edges"]==0 and after["boundary_edges"]!=0: failures.append("new_boundary")
        if result["deviation"]["normalized_max"]>args.max_error: failures.append("sampled_shape_error")
        result["failures"]=failures
        result["status"]="rejected" if failures else "candidate_needs_visual_review"
        if args.pairs or args.patch:
            # Keep the original object and data; create a separate candidate in a new file.
            duplicate=obj.copy()
            duplicate.data=obj.data.copy()
            duplicate.name=obj.name+"_retopo_candidate"
            bpy.context.scene.collection.objects.link(duplicate)
            candidate.to_mesh(duplicate.data)
            for face in duplicate.data.polygons: face.use_smooth=False
            duplicate.data.update()
            bpy.ops.wm.save_as_mainfile(filepath=str((args.output/"candidate.blend").resolve()))
        candidate.free()
    except Exception as exc:
        result["status"]="blocked"
        result["error"]=str(exc)
        raise
    finally:
        original.free()
        result["source_unchanged"]=sha(args.source)==digest
        save_report()

if __name__=="__main__":
    main()
