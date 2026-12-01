"""V4.3 local planar feature authoring, on immutable real V2 checkpoints.
No free-form boolean or general collision guarantee. Positive relief only.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require, sub, dot, cross
from mesh_edit_session import validate, fingerprint, fresh, unit, add, mul, apply
from constrained_edit import measure

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def verify(root):
    evidence=json.loads((root/"quad_evidence.json").read_text())
    require(evidence["geometry_gate"]=="passed","base geometry not passed")
    for name,sha in evidence["files"].items():
        p=Path(name)
        require(not p.is_absolute() and ".." not in p.parts,"unsafe evidence path")
        require(digest(root/p)==sha,"base evidence mismatch: "+name)
    return evidence

def offset_ring(points,distances,normal):
    # Intersection of adjacent inward-offset lines in the plane. Corresponding
    # edges remain parallel, so each strip between parallel rings is planar.
    require(len(distances)==4 and all(type(d) in (int,float) and .0001<=d<=.04 for d in distances),"four positive offsets in meters")
    dirs=[unit(sub(points[(i+1)%4],points[i])) for i in range(4)]
    inward=[unit(cross(normal,e)) for e in dirs]
    q=[]
    for i in range(4):
        prev=(i-1)%4
        a,b=inward[prev],inward[i]
        g=dot(a,b); den=1-g*g
        require(den>1e-6,"near parallel adjacent edges")
        d,e=distances[prev],distances[i]
        delta=add(mul(a,(d-g*e)/den),mul(b,(e-g*d)/den))
        q.append(add(points[i],delta))
    for i in range(4):
        require(dot(sub(q[(i+1)%4],q[i]),dirs[i])>.0005,"offset collapsed edge")
        require(all(dot(sub(p,points[i]),inward[i])>1e-6 for p in q),"offset leaves original face")
    return q

def relief(state,op):
    face=op["face"]; old=state["faces"][face][:]
    pts=[state["vertices"][v] for v in old]
    normal=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
    require(all(abs(dot(sub(p,pts[0]),normal))<1e-8 for p in pts),"target not planar")
    require(all(dot(cross(sub(pts[(i+1)%4],pts[i]),sub(pts[(i+2)%4],pts[(i+1)%4])),normal)>1e-10 for i in range(4)),"target not convex")
    prev=old; ring=pts; z=0.; new=[]
    require(1<=len(op["rings"])<=4,"ring count")
    for layer in op["rings"]:
        height=layer["rise_m"]
        require(type(height) in (int,float) and 0<=height<=.012 and z+height<=.018,"relief height")
        nxt=offset_ring(ring,layer["offset_m"],normal)
        nxt=[add(p,mul(normal,height)) for p in nxt]
        ids=[fresh(state,"vertex",p) for p in nxt]
        for i in range(4):
            j=(i+1)%4
            new.append(fresh(state,"face",[prev[i],prev[j],ids[j],ids[i]]))
        prev=ids;ring=nxt;z+=height
    state["faces"][face]=prev
    validate(state)
    return {"face":face,"border_ids":old,"feature_edge_ids":[[prev[i],prev[(i+1)%4]] for i in range(4)],"new_faces":new,"rise_m":z,"normal":normal}

def prepare(root,recipe,dest):
    evidence=verify(root)
    require(evidence["asset_id"]==recipe["base_asset_id"],"base asset mismatch")
    require(digest(root/"model.glb")==recipe["base_glb_sha256"],"base GLB mismatch")
    # The resume design is not directly listed in all old evidence versions.
    # Bind it to the sealed checkpoint and to the immutable ZIP in the workflow.
    spec=json.loads((root/"edit_resume_design.json").read_text())
    cp=json.loads((root/"edit_checkpoint.json").read_text())
    require(spec["edit_session"]["parts"]==cp["parts"],"resume/checkpoint mismatch")
    states={n:deepcopy(j["state"]) for n,j in cp["parts"].items()}
    parts={p["name"]:p for p in spec["parts"]}
    require(set(states)==set(parts)==set(recipe["base_state_sha256"]),"part set mismatch")
    baseline=deepcopy(states);receipts=[]
    for name,s in states.items():
        validate(s)
        require(fingerprint(s)==cp["parts"][name]["base_sha256"]==recipe["base_state_sha256"][name],"base state hash mismatch: "+name)
        ids=list(s["vertices"])
        require(list(s["vertices"].values())==parts[name]["vertices"] and [[ids.index(v) for v in f] for f in s["faces"].values()]==parts[name]["faces"],"resume mesh mismatch")
    allowed={n:set() for n in states}
    # Coordinated movement explicitly lists both shell and support endpoint IDs.
    for group in recipe.get("linked_moves",[]):
        delta=group["delta_m"];require(math.hypot(*delta)<=.012,"linked move exceeds budget")
        for name,ids in group["parts"].items():
            require(set(ids)<=states[name]["vertices"].keys(),"linked IDs missing")
            require(not (allowed[name]&set(ids)),"duplicate linked move")
            allowed[name].update(ids)
            apply(states[name],{"op":"move","select":"vertex","ids":ids,"delta":delta})
        receipts.append({"linked_move":group})
    for op in recipe["features"]:
        n=op["part"];s=states[n]
        require(op.get("purpose") and op["face"] in baseline[n]["faces"],"feature purpose and original face required")
        require(s["faces"][op["face"]]==baseline[n]["faces"][op["face"]],"feature repeated")
        receipts.append({"part":n,"purpose":op["purpose"],**relief(s,op)})
    rows={}
    limits=recipe["envelope_m"]
    for name,s in states.items():
        old=baseline[name];validate(s)
        require(old["vertices"].keys()<=s["vertices"].keys() and old["faces"].keys()<=s["faces"].keys(),"source ID lost")
        require(all(s["vertices"][v]==p for v,p in old["vertices"].items() if v not in allowed[name]),"protected original vertex moved")
        m=measure(s)
        require(all(q["residual_m"]<=1e-8 and q["min_signed_corner_m2"]>0 for q in m.values()),"nonplanar/folded quad: "+name)
        require(all(lo-1e-8<=p[i]<=hi+1e-8 for p in s["vertices"].values() for i,(lo,hi) in enumerate(limits)),"envelope exceeded: "+name)
        ids=list(s["vertices"]);parts[name]["vertices"]=list(s["vertices"].values())
        parts[name]["faces"]=[[ids.index(v) for v in f] for f in s["faces"].values()]
        rows[name]={"before_sha256":fingerprint(old),"after_sha256":fingerprint(s),"old_quads":len(old["faces"]),"new_quads":len(s["faces"]),"moved_original_ids":sorted(allowed[name]),"max_plane_residual_m":max(q["residual_m"] for q in m.values())}
    spec["name"]=recipe["name"];spec["quad_authoring"]["asset_id"]=recipe["asset_id"]
    spec["edit_session"]["parts"]={n:{"state":s,"base_sha256":fingerprint(s),"operations":[]} for n,s in states.items()}
    dest.write_text(json.dumps(spec,indent=2)+"\n")
    dest.with_suffix(".receipt.json").write_text(json.dumps({"format":"SERA_LOCAL_FEATURE_EDIT_V43","base_glb_sha256":recipe["base_glb_sha256"],"base_asset_id":recipe["base_asset_id"],"parts":rows,"operations":receipts,"limits":"Analytical local relief and linked endpoint movement. Collision, visual review, real frame fit and game view remain separate."},indent=2)+"\n")

def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=Path);p.add_argument("recipe",type=Path);p.add_argument("dest",type=Path);a=p.parse_args()
    prepare(a.root,json.loads(a.recipe.read_text()),a.dest)
if __name__=="__main__":main()
