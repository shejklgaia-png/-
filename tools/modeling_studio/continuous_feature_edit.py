"""V4.4: two shared cuts on a closed quad strip, followed by connected-region relief.
Restricted disk-like, boundary-only regions and a common outward translation.
Preserves every source vertex coordinate and face ID. No general boolean/collision guarantee.
"""
import argparse
import json
import math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require, sub, cross, dot
from mesh_edit_session import validate, fingerprint, fresh, unit, add, mul, edge, edges
from constrained_edit import measure
from local_feature_edit import verify, digest

FORMAT = "SERA_CONTINUOUS_FEATURE_V44"

def planar(s):
    m=measure(s)
    require(all(q["residual_m"]<=1e-8 and q["min_signed_corner_m2"]>0 for q in m.values()),"nonplanar or folded quad")
    return max(q["residual_m"] for q in m.values())

def split_band(s, op):
    # Explicit ordered opposite-edge rails: each face [a_i,a_j,b_j,b_i].
    # Closed strip means each new edge vertex is shared by exactly two source faces.
    rails=op["rails"]; faces=op["strip_faces"]; fractions=op["fractions"]
    n=len(rails)
    require(3<=n<=256 and len(faces)==n==len(fractions),"strip length")
    require(len(set(faces))==n and len({v for r in rails for v in r})==2*n,"strip is not simple")
    es=edges(s["faces"])
    for i,(a,b) in enumerate(rails):
        c,d=rails[(i+1)%n]
        want=[a,c,d,b]
        f=s["faces"][faces[i]]
        require(any(f[k:]+f[:k]==want for k in range(4)),"strip face winding/order mismatch")
        require({x[0] for x in es[edge(a,b)]}=={faces[i],faces[(i-1)%n]},"rail not shared by exactly two strip faces")
        lo,hi=fractions[i]
        require(.08<=lo<hi<=.92 and hi-lo>=.08,"invalid cut fractions")
    rings=[]
    for i,(a,b) in enumerate(rails):
        x,y=s["vertices"][a],s["vertices"][b]
        lo,hi=fractions[i]
        rings.append([a,*[fresh(s,"vertex",add(x,mul(sub(y,x),t))) for t in (lo,hi)],b])
    bands=[]
    for i,f in enumerate(faces):
        r,t=rings[i],rings[(i+1)%n]
        quads=[[r[k],t[k],t[k+1],r[k+1]] for k in range(3)]
        s["faces"][f]=quads[0]
        bands.append([f,fresh(s,"face",quads[1]),fresh(s,"face",quads[2])])
    validate(s);planar(s)
    return bands,rings

def region_relief(s, ids, delta):
    # Selected band faces must be a connected simple disk without interior vertices;
    # a shared interior edge is translated once, never walled off.
    require(2<=len(ids)<=64 and len(set(ids))==len(ids),"region size")
    require(len(delta)==3 and all(type(x) in (int,float) and math.isfinite(x) for x in delta)
            and .0005<=math.hypot(*delta)<=.012,"region translation")
    selected={f:s["faces"][f][:] for f in ids}
    es=edges(selected); boundary=[u[0][1:] for u in es.values() if len(u)==1]
    require(all(len(u) in (1,2) for u in es.values()),"region edge incidence")
    links={a:b for a,b in boundary}
    require(len(links)==len(boundary) and len(set(links.values()))==len(boundary) and set(links)==set(links.values()),"not a simple directed boundary")
    start=boundary[0][0];walk=[];v=start
    while v not in walk:
        walk.append(v);v=links[v]
    require(v==start and len(walk)==len(boundary),"multiple boundary loops")
    require(set(walk)=={v for f in selected.values() for v in f},"interior vertex not supported")
    require(len(walk)-len(es)+len(ids)==1,"region is not a disk")
    for f in selected.values():
        a,b,c=[s["vertices"][v] for v in f[:3]]
        n=unit(cross(sub(b,a),sub(c,a)))
        require(dot(n,delta)>.0001,"translation not outward on all selected faces")
    moved={v:fresh(s,"vertex",add(s["vertices"][v],delta)) for v in walk}
    for f,vs in selected.items():s["faces"][f]=[moved[v] for v in vs]
    walls=[fresh(s,"face",[a,b,moved[b],moved[a]]) for a,b in boundary]
    validate(s);planar(s)
    return {"selected_face_ids":ids,"wall_face_ids":walls,"boundary_vertex_ids":walk,
            "translated_vertex_ids":moved,"shared_feature_edges":[[moved[u[0][1]],moved[u[0][2]]] for u in es.values() if len(u)==2]}

def prepare(root,recipe,dest):
    require(recipe["format"]==FORMAT,"recipe format")
    evidence=verify(root)
    require(evidence["asset_id"]==recipe["base_asset_id"],"base asset mismatch")
    require(digest(root/"model.glb")==recipe["base_glb_sha256"],"base GLB mismatch")
    for f in ("edit_checkpoint.json","edit_resume_design.json"):
        require(f in evidence["files"],"unsealed checkpoint")
    spec=json.loads((root/"edit_resume_design.json").read_text())
    cp=json.loads((root/"edit_checkpoint.json").read_text())
    require(spec["edit_session"]["parts"]==cp["parts"],"checkpoint mismatch")
    states={n:deepcopy(j["state"]) for n,j in cp["parts"].items()}
    parts={p["name"]:p for p in spec["parts"]}
    require(set(states)==set(parts)==set(recipe["base_state_sha256"]),"part set mismatch")
    baseline=deepcopy(states);receipts=[]
    for n,s in states.items():
        validate(s)
        require(fingerprint(s)==cp["parts"][n]["base_sha256"]==recipe["base_state_sha256"][n],"base state hash mismatch")
        ids=list(s["vertices"])
        require(list(s["vertices"].values())==parts[n]["vertices"] and
            [[ids.index(v) for v in f] for f in s["faces"].values()]==parts[n]["faces"],"resume design mismatch")
    for op in recipe["operations"]:
        n=op["part"];s=states[n]
        require(bool(op.get("purpose")),"feature purpose required")
        bands,rings=split_band(s,op)
        indices=op["relief_face_indices"]
        require(len(set(indices))==len(indices) and all(type(i) is int and 0<=i<len(bands) for i in indices),"invalid relief indices")
        receipt=region_relief(s,[bands[i][1] for i in indices],op["delta_m"])
        receipts.append({"part":n,"purpose":op["purpose"],"band_face_ids":bands,"rail_vertex_ids":rings,**receipt})
    rows={}
    for n,s in states.items():
        old=baseline[n];validate(s)
        require(old["vertices"].keys()<=s["vertices"].keys() and old["faces"].keys()<=s["faces"].keys(),"lost source ID")
        require(all(s["vertices"][v]==p for v,p in old["vertices"].items()),"original vertex moved")
        require(all(lo-1e-8<=p[i]<=hi+1e-8 for p in s["vertices"].values() for i,(lo,hi) in enumerate(recipe["envelope_m"])),"envelope exceeded")
        residual=planar(s)
        ids=list(s["vertices"]);parts[n]["vertices"]=list(s["vertices"].values())
        parts[n]["faces"]=[[ids.index(v) for v in f] for f in s["faces"].values()]
        rows[n]={"before_sha256":fingerprint(old),"after_sha256":fingerprint(s),
                 "old_quads":len(old["faces"]),"new_quads":len(s["faces"]),
                 "old_vertices":len(old["vertices"]),"new_vertices":len(s["vertices"]),
                 "max_plane_residual_m":residual,"original_vertices_moved":0}
    require(sum(r["new_quads"] for r in rows.values())<=recipe["max_quads"],"quad budget exceeded")
    spec["name"]=recipe["name"];spec["quad_authoring"]["asset_id"]=recipe["asset_id"]
    spec["quad_authoring"]["stage"]="silhouette"
    spec["quad_authoring"]["shape_hierarchy"]="SERA_SHAPE_HIERARCHY_V1"
    spec["clay_review"]=True
    spec["edit_session"]["parts"]={n:{"state":s,"base_sha256":fingerprint(s),"operations":[]} for n,s in states.items()}
    dest.write_text(json.dumps(spec,indent=2)+"\n")
    dest.with_suffix(".receipt.json").write_text(json.dumps({"format":FORMAT,"base_glb_sha256":recipe["base_glb_sha256"],"parts":rows,"operations":receipts,
       "limits":"Closed opposite-edge strip and common outward translation; no arbitrary paths, holes, interior-vertex regions, general collision or aesthetic approval."},indent=2)+"\n")

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("root",type=Path);p.add_argument("recipe",type=Path);p.add_argument("dest",type=Path)
    a=p.parse_args();prepare(a.root,json.loads(a.recipe.read_text()),a.dest)

if __name__=="__main__":main()
