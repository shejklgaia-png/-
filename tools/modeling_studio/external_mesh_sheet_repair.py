"""V4: conservative surface-sheet separation and boundary diagnostics in Modesta."""
import json, sys, math
from collections import defaultdict, deque
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh, sha
from external_mesh_repair import edges, diagnosis

def normal(v,p):
    a=Vector((0,0,0))
    for i,j in zip(p,p[1:]+p[:1]): a+=v[i].cross(v[j])
    return a.normalized() if a.length else a

def groups(adj, nodes):
    unseen=set(nodes)
    while unseen:
        start=min(unseen); unseen.remove(start); q=[start]; out=[]
        while q:
            i=q.pop();out.append(i)
            for j in sorted(adj.get(i,())):
                if j in unseen: unseen.remove(j);q.append(j)
        yield sorted(out)

def connect(adj,i,j):
    adj[i].add(j);adj[j].add(i)

def classify(v,polys,origin,scale):
    e=edges(polys); adj=defaultdict(set)
    for (a,b),fs in e.items():
        if len(fs)==1:connect(adj,a,b)
    result=[]
    for g in groups(adj,adj):
        points=[v[i] for i in g]
        lo=[min(p[k] for p in points) for k in range(3)]
        hi=[max(p[k] for p in points) for k in range(3)]
        extent=(Vector(hi)-Vector(lo)).length
        loop=all(len(adj[i])==2 for i in g)
        result.append({"vertices":g,"source_vertices":[origin[i] for i in g],
            "edge_count":sum(len(adj[i]) for i in g)//2,
            "kind":"closed_loop" if loop else "open_or_branched_network",
            "bounds":[lo,hi],"relative_extent":extent/scale,
            "semantic_status":"unclassified_keep_open"})
    return result

def separate(v0,polys):
    """Preserve every position and face; only split vertex indices at distinct fans."""
    e=edges(polys); fans=defaultdict(set); incident=defaultdict(set)
    n=[normal(v0,p) for p in polys]; decisions=[]; targets=set()
    for i,p in enumerate(polys):
        for a in p:incident[a].add(i)
    for key,fs in sorted(e.items()):
        pairs=[]
        if len(fs)==2:
            pairs=[(fs[0][0],fs[1][0])]
        elif len(fs)>2:
            opts=sorted([(n[i].dot(n[j]),i,j) for i,a in fs for j,b in fs if i<j and a!=b],reverse=True)
            best=opts[0] if opts else None
            confident=bool(best and best[0]>=.85 and (len(opts)==1 or best[0]-opts[1][0]>=.12))
            if confident:
                pairs=[(best[1],best[2])];targets.update(key)
            else: pairs=[(fs[0][0],f[0]) for f in fs[1:]]
            decisions.append({"edge":list(key),"incident_faces":[x[0] for x in fs],
                "candidates":[list(x) for x in opts],"decision":"separate_candidate" if confident else "ambiguous_preserve"})
        for a in key:
            for i,j in pairs:connect(fans,(a,i),(a,j))
    v=list(v0); origin=list(range(len(v))); lookup={}
    for a,fs in sorted(incident.items()):
        if a not in targets:
            for i in fs:lookup[(a,i)]=a
            continue
        for k,g in enumerate(groups(fans,[(a,i) for i in fs])):
            idx=a if k==0 else len(v)
            if k: v.append(v0[a].copy());origin.append(a)
            for node in g:lookup[node]=idx
    out=[[lookup[(a,i)] for a in p] for i,p in enumerate(polys)]
    # Each source edge can split into multiple index edges, never combine.
    before=diagnosis(polys);after=diagnosis(out)
    if len(after["nonmanifold_edges"])>=len(before["nonmanifold_edges"]) or len(after["winding_conflicts"])>len(before["winding_conflicts"]):
        return list(v0),list(range(len(v0))),[list(p) for p in polys],decisions,"preserved_no_improvement"
    if any([origin[j] for j in q]!=p for p,q in zip(polys,out)):
        raise ValueError("source polygon mismatch")
    return v,origin,out,decisions,"candidate"

def outward(v,polys,scale):
    e=edges(polys); adj=defaultdict(set); face_edges=defaultdict(list)
    for k,fs in e.items():
        for i,_ in fs:face_edges[i].append(k)
        for j in range(1,len(fs)):connect(adj,fs[0][0],fs[j][0])
    reports=[]
    for g in groups(adj,range(len(polys))):
        es={k for i in g for k in face_edges[i]}
        closed=all(len(e[k])==2 and e[k][0][1]!=e[k][1][1] for k in es)
        volume=None;action="open_or_unresolved"
        if closed:
            center=v[polys[g[0]][0]]
            volume=sum((v[p[0]]-center).dot((v[p[j]]-center).cross(v[p[j+1]]-center))/6 for i in g for p in (polys[i],) for j in range(1,len(p)-1))
            if abs(volume)<=scale**3*1e-12:action="near_zero_volume_unresolved"
            elif volume<0:
                for i in g:polys[i].reverse()
                action="closed_component_reversed"
            else:action="closed_component_positive"
        reports.append({"faces":g,"closed_consistent_edges":closed,"signed_volume_before":volume,"action":action})
    return reports

def build(source,plan,prior,out):
    d=json.loads(plan.read_text()); r=json.loads(prior.read_text())
    if d["format"]!="SERA_EXTERNAL_MESH_PLAN_V2" or r["format"]!="SERA_EXTERNAL_REPAIR_V3" or r["registration"]!="blocked" or r["source_sha256"]!=sha(source) or r["plan_sha256"]!=sha(plan) or d["source_sha256"]!=sha(source):raise ValueError("input provenance mismatch")
    v0=[Vector(p) for p in d["vertices"]];scale=Vector([max(p[k] for p in v0)-min(p[k] for p in v0) for k in range(3)]).length
    expected={p["name"]:p["source_faces"] for p in d["parts"]}
    if len(r["parts"])!=len(expected) or {p["name"] for p in r["parts"]}!=set(expected):raise ValueError("part mismatch")
    out.mkdir(parents=True,exist_ok=False);bpy.ops.wm.read_factory_settings(use_empty=True); reports=[]
    for p in r["parts"]:
        polys=[list(x) for x in p["polygons"]];lineage=p["lineage"]
        if len(polys)!=len(lineage) or sorted(i for a in lineage for i in a)!=sorted(expected[p["name"]]):raise ValueError("lineage mismatch")
        if any(set(poly)!={i for j in a for i in d["triangles"][j]} for poly,a in zip(polys,lineage)):raise ValueError("original face vertex mismatch")
        before=diagnosis(polys);v,orig,new,decisions,status=separate(v0,polys)
        closed=outward(v,new,scale);after=diagnosis(new)
        if len(after["winding_conflicts"])>len(before["winding_conflicts"]) or len(after["nonmanifold_edges"])>len(before["nonmanifold_edges"]):raise ValueError("topology regression")
        if any(set(orig[j] for j in q)!=set(p0) for p0,q in zip(polys,new)):raise ValueError("position lineage mismatch")
        obj=make_mesh(p["name"],v,new)
        obj["repair_status"]="candidate_only"
        reports.append({"name":p["name"],"status":status,"before":before,"after":after,"added_vertex_indices":len(v)-len(v0),"vertex_origin":orig,"polygons":new,"lineage":lineage,"nonmanifold_decisions":decisions,"boundary_before":classify(v0,polys,list(range(len(v0))),scale),"boundary_after":classify(v,new,orig,scale),"closed_orientation":closed})
    blend=out/"sheet_candidate.blend";glb=out/"sheet_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend));bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB")
    (out/"sheet_report.json").write_text(json.dumps({"format":"SERA_EXTERNAL_SHEET_REPAIR_V4","registration":"blocked","source_sha256":sha(source),"plan_sha256":sha(plan),"prior_sha256":sha(prior),"parts":reports,"blend_sha256":sha(blend),"glb_sha256":sha(glb),"limitations":["Index separation may introduce coincident open seams; not watertight repair","No original vertex moves or face deletion, no gap filling","Boundary semantic classification requires visual review","Closed-component volume is a direction heuristic, not self-intersection or nested-shell proof","No full quad, connector, materials or rig approval"]},indent=2))

if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))
