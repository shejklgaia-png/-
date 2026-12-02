"""Conservative V3 external mesh candidate repair; Blender production only."""
import hashlib, json, sys
from collections import defaultdict, deque
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh, sha

def edges(polys):
    e=defaultdict(list)
    for i,p in enumerate(polys):
        for a,b in zip(p,p[1:]+p[:1]):
            e[tuple(sorted((a,b)))].append((i,a<b))
    return e

def diagnosis(polys):
    e=edges(polys)
    return {"triangles":sum(len(p)==3 for p in polys),"quads":sum(len(p)==4 for p in polys),
        "boundary_edges":[list(k) for k,x in e.items() if len(x)==1],
        "nonmanifold_edges":[list(k) for k,x in e.items() if len(x)>2],
        "winding_conflicts":[list(k) for k,x in e.items() if len(x)==2 and x[0][1]==x[1][1]]}

def orient(polys):
    adj=defaultdict(list)
    for x in edges(polys).values():
        if len(x)==2:
            (i,a),(j,b)=x
            adj[i].append((j,a==b)); adj[j].append((i,a==b))
    visited=set(); changed=[]; unresolved=[]
    for seed in range(len(polys)):
        if seed in visited: continue
        flips={seed:False}; q=deque([seed]); consistent=True
        while q:
            i=q.popleft()
            for j,diff in adj[i]:
                expected=flips[i]^diff
                if j in flips:
                    if flips[j]!=expected: consistent=False
                else: flips[j]=expected; q.append(j)
        visited.update(flips)
        if not consistent: unresolved.append(sorted(flips)); continue
        inverse=sum(flips.values())>len(flips)/2
        for i,f in flips.items():
            if f^inverse: polys[i]=list(reversed(polys[i])); changed.append(i)
    return changed,unresolved

def merge_quads(v,polys,lineage,tol):
    from math import cos,radians
    threshold=cos(radians(5)); choices=[]
    for e,fs in edges(polys).items():
        if len(fs)!=2: continue
        (i,a),(j,b)=fs
        if a==b or len(polys[i])!=3 or len(polys[j])!=3: continue
        pi,pj=polys[i],polys[j]
        ni=(v[pi[1]]-v[pi[0]]).cross(v[pi[2]]-v[pi[0]])
        nj=(v[pj[1]]-v[pj[0]]).cross(v[pj[2]]-v[pj[0]])
        if ni.length==0 or nj.length==0: continue
        ni.normalize();nj.normalize(); dot=ni.dot(nj)
        if dot<threshold: continue
        directed=[(a,b) for p in (pi,pj) for a,b in zip(p,p[1:]+p[:1]) if tuple(sorted((a,b)))!=e]
        nxt=dict(directed)
        if len(nxt)!=4: continue
        q=[min(nxt)]
        for _ in range(3):
            if q[-1] not in nxt: break
            q.append(nxt[q[-1]])
        if len(set(q))!=4 or nxt.get(q[-1])!=q[0]: continue
        p=[v[k] for k in q]; n=ni+nj;n.normalize()
        if max(abs((x-p[0]).dot(n)) for x in p)>tol: continue
        d=[p[(k+1)%4]-p[k] for k in range(4)]
        if min(d[k].cross(d[(k+1)%4]).dot(n) for k in range(4))<=1e-12: continue
        choices.append((-dot,i,j,q))
    used=set(); merged={}
    for _,i,j,q in sorted(choices):
        if i in used or j in used:continue
        used.update((i,j));merged[i]=(j,q)
    out=[]; links=[]
    for i,p in enumerate(polys):
        if i in merged:
            j,q=merged[i];out.append(q);links.append(lineage[i]+lineage[j])
        elif i not in used:out.append(p);links.append(lineage[i])
    return out,links,len(merged)

def build(source,plan,out):
    d=json.loads(plan.read_text())
    if d["format"]!="SERA_EXTERNAL_MESH_PLAN_V2" or d["source_sha256"]!=sha(source) or d["registration"]!="blocked":raise ValueError("plan/source mismatch")
    v=[Vector(p) for p in d["vertices"]]; f=d["triangles"];parts=d["parts"]
    if sorted(i for p in parts for i in p["source_faces"])!=list(range(len(f))):raise ValueError("face coverage")
    diag=Vector([max(p[k] for p in v)-min(p[k] for p in v) for k in range(3)]).length
    out.mkdir(parents=True,exist_ok=False); bpy.ops.wm.read_factory_settings(use_empty=True)
    report=[]
    for p in parts:
        polys=[list(x) for x in p["candidate_polygons"]]; links=[list(x) for x in p["lineage"]]
        before=diagnosis(polys); changes,unresolved=orient(polys)
        repaired,links,n=merge_quads(v,polys,links,diag*1e-4)
        after=diagnosis(repaired)
        if sorted(i for a in links for i in a)!=sorted(p["source_faces"]):raise ValueError("lineage coverage")
        if set(map(tuple,before["boundary_edges"]))!=set(map(tuple,after["boundary_edges"])) or set(map(tuple,before["nonmanifold_edges"]))!=set(map(tuple,after["nonmanifold_edges"])):raise ValueError("protected topology changed")
        if len(after["winding_conflicts"])>len(before["winding_conflicts"]):raise ValueError("winding regression")
        make_mesh(p["name"],d["vertices"],repaired)
        report.append({"name":p["name"],"before":before,"after":after,"flipped_source_faces":[p["lineage"][i] for i in changes],"unresolved_orientation_islands":unresolved,"added_quad_pairs":n,"polygons":repaired,"lineage":links})
    blend=out/"repair_candidate.blend"; glb=out/"repair_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend));bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB")
    (out/"repair_report.json").write_text(json.dumps({"format":"SERA_EXTERNAL_REPAIR_V3","source_sha256":sha(source),"plan_sha256":sha(plan),"registration":"blocked","parts":report,"blend_sha256":sha(blend),"glb_sha256":sha(glb),"limits":{"angle_degrees":5,"planar_tolerance":diag*1e-4},"limitations":["Open surfaces: relative orientation only, not guaranteed outward","Boundary and nonmanifold edges retained for local manual repair","Partial quad conversion; no approved topology, materials, connectors or rig"]},indent=2))

if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))
