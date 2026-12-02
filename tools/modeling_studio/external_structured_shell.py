"""V9 exploratory six-patch all-quad shell rebuild; separate from the accepted source.
A structured external envelope, not a feature-traced final armor or game model.
"""
import json,math,sys
from pathlib import Path
from collections import Counter
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh,sha
from external_mesh_retopo import compact,islands,extent,surface_error,volume
from external_mesh_repair import edges

TARGETS=("head_shell_candidate","torso_shell_candidate")
# Explicit six quadrilateral domains with a shared cube lattice. Retain source
# aspect ratio in the ray directions; no original triangle pairing or QuadriFlow.
GRIDS=(8,12)
def bounds(v):
    return [Vector([fn(p[i] for p in v) for i in range(3)]) for fn in (min,max)]
def quality(v,p):
    angles=[];ratios=[];warps=[];deg=0
    for f in p:
        q=[v[i] for i in f]
        lengths=[(b-a).length for a,b in zip(q,q[1:]+q[:1])]
        if min(lengths)<=1e-9:
            deg+=1;continue
        ratios.append(max(lengths)/min(lengths))
        for i,a in enumerate(q):
            b=q[i-1]-a;c=q[(i+1)%len(q)]-a
            angles.append(math.degrees(math.acos(max(-1,min(1,b.normalized().dot(c.normalized()))))))
        if len(q)==4:
            n=(q[1]-q[0]).cross(q[2]-q[0])
            if n.length>1e-12:warps.append(abs((q[3]-q[0]).dot(n.normalized()))/max(lengths))
            else:deg+=1
    e=edges(p)
    return {"vertices":len(v),"faces":len(p),"quads":sum(len(f)==4 for f in p),"triangles":sum(len(f)==3 for f in p),"degenerate_faces":deg,"min_angle_deg":min(angles,default=None),"angles_below_10deg":sum(a<10 for a in angles),"angle_count":len(angles),"edge_aspect_max":max(ratios,default=None),"quad_warp_max_relative":max(warps,default=None),"boundary_edges":sum(len(x)==1 for x in e.values()),"nonmanifold_edges":sum(len(x)>2 for x in e.values()),"winding_conflicts":sum(len(x)==2 and x[0][1]==x[1][1] for x in e.values())}
def rebuild(v,p,n):
    low,high=bounds(v);c=(low+high)*.5;h=(high-low)*.5;diag=extent(v)
    tree=BVHTree.FromPolygons(v,p,all_triangles=False)
    pts={};keys=[];faces=[];miss=[]
    def vertex(k):
        if k in pts:return
        direction=Vector([(2*k[i]/n-1)*h[i] for i in range(3)]).normalized()
        hit=tree.ray_cast(c+direction*diag*2,-direction,diag*2)
        if hit[0] is None:
            pts[k]=None;miss.append(k)
        else:pts[k]=hit[0].copy()
    for axis in range(3):
        u=(axis+1)%3;w=(axis+2)%3
        for sign in (0,n):
            def key(a,b):
                k=[0,0,0];k[axis]=sign;k[u]=a;k[w]=b;return tuple(k)
            for i in range(n):
                for j in range(n):
                    f=[key(i,j),key(i+1,j),key(i+1,j+1),key(i,j+1)]
                    if sign==0:f.reverse()
                    for k in f:vertex(k)
                    if all(pts[k] is not None for k in f):faces.append(f)
    # Mirroring is permitted only when measured bilateral disagreement is small.
    # Missing intersections are never invented, and asymmetric details are retained.
    pairs=[];pair_error=[]
    for k,a in pts.items():
        t=(n-k[0],k[1],k[2]);b=pts.get(t)
        if k<=t and a is not None and b is not None:
            reflected=Vector((-b.x,b.y,b.z))
            pair_error.append((a-reflected).length);pairs.append((k,t,a,reflected))
    symmetry=max(pair_error,default=0)
    mirror=not miss and abs(c.x)<diag*.001 and symmetry<=diag*.005
    if mirror:
        for k,t,a,b in pairs:
            q=(a+b)*.5;pts[k]=q;pts[t]=Vector((-q.x,q.y,q.z))
    used=sorted({k for f in faces for k in f});idx={k:i for i,k in enumerate(used)}
    w=[pts[k] for k in used];q=[[idx[k] for k in f] for f in faces]
    if not q:raise ValueError("no sampled shell")
    if not miss and volume(w,q)<0:q=[f[::-1] for f in q]
    m=quality(w,q)
    e0,r0=surface_error(v,p,w,q);e1,r1=surface_error(w,q,v,p)
    m.update({"grid":n,"missed_ray_count":len(miss),"omitted_quad_count":6*n*n-len(q),"source_to_candidate_max":e0,"candidate_to_source_max":e1,"source_to_candidate_rms":r0,"candidate_to_source_rms":r1,"relative_max_error":max(e0,e1)/diag,"relative_rms_error":max(r0,r1)/diag,"mirrored":mirror,"max_bilateral_sample_error":symmetry,"source_diagonal":diag})
    # Review thresholds are provisional; holes/feature loss cannot be approved by this metric.
    m["geometry_gate"]=not miss and not m["degenerate_faces"] and not m["nonmanifold_edges"] and not m["winding_conflicts"] and m["angles_below_10deg"]==0 and m["relative_max_error"]<=.02 and m["quad_warp_max_relative"] is not None and m["quad_warp_max_relative"]<=.12
    return w,q,m

def build(source,plan,sheet,out):
    d=json.loads(plan.read_text());r=json.loads(sheet.read_text())
    if d["source_sha256"]!=sha(source) or r["format"]!="SERA_EXTERNAL_SHEET_REPAIR_V4" or r["registration"]!="blocked" or r["source_sha256"]!=sha(source) or r["plan_sha256"]!=sha(plan):raise ValueError("source provenance")
    v0=[Vector(x) for x in d["vertices"]];lookup={p["name"]:p for p in r["parts"]};expected={p["name"]:p["source_faces"] for p in d["parts"]}
    out.mkdir(parents=True,exist_ok=False)
    data={}
    for name in TARGETS:
        a=lookup[name];origin=a["vertex_origin"];p=a["polygons"];links=a["lineage"]
        if len(p)!=len(links) or sorted(j for l in links for j in l)!=sorted(expected[name]):raise ValueError("lineage")
        if any(set(origin[i] for i in f)!={j for k in l for j in d["triangles"][k]} for f,l in zip(p,links)):raise ValueError("vertex lineage")
        v=[v0[i] for i in origin];groups=sorted(islands(p),key=lambda i:(-len(i),min(i)))
        major=groups[0];a,b=compact(v,[p[i] for i in major])
        data[name]=(a,b,{"source":quality(a,b),"source_original_faces":len([j for i in major for j in links[i]]),"excluded_islands":[len(i) for i in groups[1:]],"excluded_original_face_count":sum(len(links[i]) for group in groups[1:] for i in group)})
    reports=[]
    # Export the exact selected reference surfaces separately for direct comparison.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name,(v,p,_) in data.items():make_mesh(name,v,p)
    ref=out/"reference_shells.glb";bpy.ops.export_scene.gltf(filepath=str(ref),export_format="GLB")
    files=[ref]
    for n in GRIDS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        metrics=[]
        for name,(v,p,meta) in data.items():
            w,q,m=rebuild(v,p,n);obj=make_mesh(name+"_structured",w,q)
            obj["review_only"]=True;obj["source_part"]=name
            metrics.append({"name":name,**meta,"candidate":m})
        b=out/f"structured_q{n}.blend";g=out/f"structured_q{n}.glb"
        bpy.ops.wm.save_as_mainfile(filepath=str(b));bpy.ops.export_scene.gltf(filepath=str(g),export_format="GLB")
        files.extend((b,g));reports.append({"grid":n,"parts":metrics})
    (out/"structured_report.json").write_text(json.dumps({"format":"SERA_EXTERNAL_STRUCTURED_SHELL_V9","registration":"blocked","source_sha256":sha(source),"plan_sha256":sha(plan),"sheet_sha256":sha(sheet),"candidates":reports,"output_sha256":{p.name:sha(p) for p in files},"limitations":["Six explicit quad patches projected to the external surface; not manual feature-line tracing","Only the largest island of each head and torso shell; tabs, ear islands, joints and other body parts omitted from this comparison","Missing rays omit affected faces; potential closing of source openings and loss of recesses are not approved","Nonplanar quads and sampled surface errors must be reviewed; self-intersections, original edge flow, visor separation and true mechanical fit are not established","No replacement of V8, no public transfer, no game registration"]},indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))
