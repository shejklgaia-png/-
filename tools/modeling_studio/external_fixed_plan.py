"""Validate frozen external mesh plan against independently recomputed source geometry."""
import json,sys,hashlib,shutil
from collections import Counter
from pathlib import Path
import numpy as np

def require(ok,message):
    if not ok: raise ValueError(message)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def directed(poly):return [(a,b) for a,b in zip(poly,poly[1:]+poly[:1])]
def cycle(poly):return min(tuple(poly[i:]+poly[:i]) for i in range(len(poly)))

def validate(source,assignment,frozen,recomputed,output,receipt):
    a=json.loads(frozen.read_text());b=json.loads(recomputed.read_text());g=json.loads(assignment.read_text())
    digest=sha(source)
    for d in (a,b):
        require(d["format"]=="SERA_EXTERNAL_MESH_PLAN_V2" and d["registration"]=="blocked" and d["source_sha256"]==digest,"source or plan provenance")
    require(g["source_sha256"]==digest,"assignment provenance")
    require(a["triangles"]==b["triangles"],"original triangle mismatch")
    v=np.asarray(a["vertices"],dtype=np.float64);w=np.asarray(b["vertices"],dtype=np.float64)
    require(v.shape==w.shape and v.ndim==2 and v.shape[1]==3 and np.isfinite(v).all() and np.isfinite(w).all(),"invalid vertices")
    require(np.allclose(v,w,rtol=1e-9,atol=1e-10),"original vertex mismatch")
    f=a["triangles"]
    require(all(len(t)==3 and len(set(t))==3 and all(type(i) is int and 0<=i<len(v) for i in t) for t in f),"source triangle indices")
    scale=float(np.linalg.norm(np.ptp(v,axis=0)));require(scale>0,"invalid extent")
    incidence=Counter(tuple(sorted(e)) for t in f for e in directed(t))
    summary={"source_triangles":len(f),"source_vertices":len(v),"components":sum(len(cs) for cs in g["groups"].values()),"parts":len(g["groups"]),"boundary_edges":sum(n==1 for n in incidence.values()),"nonmanifold_edges":sum(n>2 for n in incidence.values())}
    ap={p["name"]:p for p in a["parts"]};bp={p["name"]:p for p in b["parts"]}
    require(len(ap)==len(a["parts"]) and len(bp)==len(b["parts"]) and set(ap)==set(bp)==set(g["groups"]),"part names")
    changed=[];all_ids=[];quad_total=0;tri_total=0
    for key in summary:require(a["summary"][key]==b["summary"][key]==summary[key],"source summary: "+key)
    for name,p in ap.items():
        q=bp[name]; ids=p["source_faces"]
        require(p["component_ids"]==q["component_ids"]==g["groups"][name] and ids==q["source_faces"],"part assignment: "+name)
        require(ids==sorted(set(ids)) and all(type(i) is int and 0<=i<len(f) for i in ids),"part source faces")
        all_ids.extend(ids)
        polygons=p["candidate_polygons"];links=p["lineage"]
        require(len(polygons)==len(links),"lineage length")
        require(sorted(i for link in links for i in link)==ids,"lineage coverage: "+name)
        nquad=0;ntri=0
        for poly,link in zip(polygons,links):
            require(len(link) in (1,2) and all(type(i) is int and 0<=i<len(f) for i in link),"lineage index")
            require(len(poly)==len(link)+2 and len(set(poly))==len(poly) and all(type(i) is int and 0<=i<len(v) for i in poly),"polygon indices")
            if len(link)==1:
                require(cycle(poly)==cycle(f[link[0]]),"triangle orientation")
                ntri+=1;continue
            t,u=(f[i] for i in link)
            shared=set(t)&set(u)
            require(len(shared)==2 and incidence[tuple(sorted(shared))]==2,"not a two-face shared edge")
            require(set(poly)==set(t)|set(u),"quad vertex lineage")
            boundary=Counter(e for tri in (t,u) for e in directed(tri) if set(e)!=shared)
            require(boundary==Counter(directed(poly)),"quad oriented boundary")
            inner=[e for tri in (t,u) for e in directed(tri) if set(e)==shared]
            require(len(inner)==2 and inner[0]==inner[1][::-1],"shared edge orientation")
            p0,p1=v[t],v[u];n=np.cross(p0[1]-p0[0],p0[2]-p0[0]);m=np.cross(p1[1]-p1[0],p1[2]-p1[0])
            require(np.linalg.norm(n)>0 and np.linalg.norm(m)>0,"degenerate source quad")
            n/=np.linalg.norm(n);m/=np.linalg.norm(m)
            require(float(n@m)>=float(np.cos(np.deg2rad(1.0)))-1e-12,"quad normal angle")
            pts=v[poly];require(float(np.max(np.abs((pts-pts[0])@n)))<=scale*1e-5+scale*1e-12,"quad planarity")
            edges=np.roll(pts,-1,axis=0)-pts
            require(float(np.min(np.cross(edges,np.roll(edges,-1,axis=0))@n))>scale**2*1e-10,"quad convexity")
            nquad+=1
        require(p["quads"]==nquad and p["triangles_remaining"]==ntri,"part face counts")
        quad_total+=nquad;tri_total+=ntri
        if any(p[k]!=q[k] for k in ("candidate_polygons","lineage","quads","triangles_remaining")):changed.append(name)
    require(sorted(all_ids)==list(range(len(f))),"global face coverage")
    require(a["summary"]["candidate_quads"]==quad_total and a["summary"]["remaining_triangles"]==tri_total and 2*quad_total+tri_total==len(f),"frozen totals")
    require(not output.exists() and not receipt.exists(),"output already exists")
    shutil.copyfile(frozen,output)
    require(sha(output)==sha(frozen),"copy digest")
    receipt.write_text(json.dumps({"format":"SERA_EXTERNAL_FIXED_PLAN_RECEIPT_V1","registration":"blocked","source_sha256":digest,"assignment_sha256":sha(assignment),"frozen_sha256":sha(frozen),"recomputed_sha256":sha(recomputed),"production_plan_sha256":sha(output),"source_geometry_and_assignment_match":True,"frozen_quad_geometry_validated":True,"original_face_count":len(f),"frozen_quad_count":quad_total,"frozen_triangle_count":tri_total,"recomputed_pairing_diff_parts":changed,"selection":"immutable_frozen_plan"},indent=2))
if __name__=="__main__":
    validate(*(Path(x).resolve() for x in sys.argv[1:]))
