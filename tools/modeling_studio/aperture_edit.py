"""V4.5: paired-face aperture and blind pocket on verified quad checkpoints.
Restricted +Z-facing planar faces with opposing backing, rectangular XY footprint,
strict margins, conservative obstruction checks. No general boolean or open notch.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,sub,cross,dot
from mesh_edit_session import validate,fingerprint,fresh,unit,edges
from continuous_feature_edit import planar
from local_feature_edit import verify,digest

FORMAT="SERA_APERTURE_EDIT_V45"

def face_points(s,f):
    return [s["vertices"][v] for v in s["faces"][f]]

def plane(s,f):
    p=face_points(s,f)
    n=unit(cross(sub(p[1],p[0]),sub(p[2],p[0])))
    require(abs(n[2])>=.8 and all(abs(dot(n,sub(x,p[0])))<1e-8 for x in p),"target must be near-horizontal planar quad")
    return p,n

def projected(p,n,xy,margin):
    # The XY projection of a convex planar quad is convex for |nz| >= .8.
    for i,a in enumerate(p):
        b=p[(i+1)%4];dx,dy=b[0]-a[0],b[1]-a[1]
        signed=(dx*(xy[1]-a[1])-dy*(xy[0]-a[0]))*(1 if n[2]>0 else -1)
        require(signed>=margin*math.hypot(dx,dy),"opening footprint too close to face boundary")
    x,y=xy
    a=p[0]
    return [x,y,a[2]-(n[0]*(x-a[0])+n[1]*(y-a[1]))/n[2]]

def match_ring(p,n,rectangle,margin):
    xy=rectangle if n[2]>0 else list(reversed(rectangle))
    q=[projected(p,n,x,margin) for x in xy]
    variants=[q[i:]+q[:i] for i in range(4)]
    return min(variants,key=lambda r:sum(math.dist(a,b)**2 for a,b in zip(p,r)))

def bb(p):
    return [(min(v[i] for v in p),max(v[i] for v in p)) for i in range(3)]

def clear_prism(states,name,skip,points):
    box=bb(points)
    for part,s in states.items():
        for f in s["faces"]:
            if part==name and f in skip:continue
            other=bb(face_points(s,f))
            if all(min(a[1],b[1])>=max(a[0],b[0])-1e-8 for a,b in zip(box,other)):
                raise ValueError("cut corridor intersects face AABB: "+part+"/"+f)
    return box

def ring(s,f,q):
    old=s["faces"][f][:]
    ids=[fresh(s,"vertex",v) for v in q]
    created=[]
    for i in range(4):
        j=(i+1)%4
        quad=[old[i],old[j],ids[j],ids[i]]
        if i==0:s["faces"][f]=quad
        else:created.append(fresh(s,"face",quad))
    return ids,created

def topology(s):
    v=s["vertices"];f=s["faces"]
    return len(v)-len(edges(f))+len(f)

def volume(s):
    v=s["vertices"];total=0.
    for f in s["faces"].values():
        a,b,c,d=[v[i] for i in f]
        total+=(dot(a,cross(b,c))+dot(a,cross(c,d)))/6
    return total

def cut(states,op):
    name=op["part"];s=states[name];a,b=op["outer_face"],op["backing_face"]
    require(a!=b and op["purpose"],"target pair/purpose")
    p,n=plane(s,a);q,m=plane(s,b)
    require(n[2]>.8 and m[2]<-.8,"opposite-facing walls required")
    x0,x1,y0,y1=op["rectangle_xy_m"]
    require(all(type(x) in (int,float) and math.isfinite(x) for x in (x0,x1,y0,y1)) and .003<=x1-x0<=.05 and .003<=y1-y0<=.05,"rectangle dimensions")
    margin=op["min_margin_m"]
    require(.001<=margin<=.02,"margin")
    rect=[[x0,y0],[x1,y0],[x1,y1],[x0,y1]]
    outer=match_ring(p,n,rect,margin)
    inner=match_ring(q,m,rect,margin)
    back={tuple(v[:2]):v for v in inner}
    thick=[v[2]-back[tuple(v[:2])][2] for v in outer]
    require(min(thick)>=.002 and max(thick)<=.025,"paired wall thickness outside supported range")
    chi0=topology(s);v0=volume(s)
    kind=op["kind"];walls=[]
    if kind=="through":
        corridor=clear_prism(states,name,{a,b},outer+inner)
        oi,of=ring(s,a,outer);ii,inf=ring(s,b,inner)
        mapped={tuple(v[:2]):i for v,i in zip(inner,ii)}
        for k in range(4):
            j=(k+1)%4
            walls.append(fresh(s,"face",[oi[k],oi[j],mapped[tuple(outer[j][:2])],mapped[tuple(outer[k][:2])]]))
        expected=chi0-2;remaining=None
    elif kind=="pocket":
        depth=op["depth_z_m"];remaining=min(thick)-depth
        require(.0005<=depth<=.008 and .002<=op["min_remaining_wall_m"]<=.012 and remaining>=op["min_remaining_wall_m"],"pocket remaining thickness")
        floor=[[v[0],v[1],v[2]-depth] for v in outer]
        corridor=clear_prism(states,name,{a},outer+floor)
        oi,of=ring(s,a,outer);fi=[fresh(s,"vertex",v) for v in floor]
        for k in range(4):
            j=(k+1)%4;walls.append(fresh(s,"face",[oi[k],oi[j],fi[j],fi[k]]))
        inf=[fresh(s,"face",fi)];expected=chi0
    else:raise ValueError("unsupported cut kind")
    validate(s);res=planar(s)
    v1=volume(s);chi1=topology(s)
    require(chi1==expected and 0<v1<v0-1e-12,"unexpected topology/removed volume")
    return {"kind":kind,"part":name,"purpose":op["purpose"],"outer_face":a,"backing_face":b,
      "rectangle_xy_m":op["rectangle_xy_m"],"axial_thickness_range_m":[min(thick),max(thick)],
      "min_remaining_axial_wall_m":remaining,"cut_corridor_bounds_m":corridor,
      "wall_face_ids":walls,"new_outer_ring_face_ids":of,"new_inner_or_floor_face_ids":inf,
      "euler_before":chi0,"euler_after":chi1,"removed_volume_m3":v0-v1,
      "max_plane_residual_m":res,"original_face_ids_reassigned_to_ring":([a,b] if kind=="through" else [a])}

def prepare(root,recipe,dest):
    require(recipe["format"]==FORMAT,"recipe format")
    evidence=verify(root)
    require(evidence["asset_id"]==recipe["base_asset_id"] and digest(root/"model.glb")==recipe["base_glb_sha256"],"base asset/GLB mismatch")
    for f in ("edit_checkpoint.json","edit_resume_design.json"):require(f in evidence["files"],"unsealed checkpoint")
    spec=json.loads((root/"edit_resume_design.json").read_text())
    cp=json.loads((root/"edit_checkpoint.json").read_text())
    require(spec["edit_session"]["parts"]==cp["parts"],"checkpoint mismatch")
    states={n:deepcopy(j["state"]) for n,j in cp["parts"].items()}
    parts={p["name"]:p for p in spec["parts"]};baseline=deepcopy(states)
    require(set(states)==set(parts)==set(recipe["base_state_sha256"]),"part set mismatch")
    for n,s in states.items():
        validate(s)
        require(set(parts[n])<={"shape","name","material","vertices","faces"} and parts[n]["shape"]=="mesh","common-frame explicit mesh required")
        require(fingerprint(s)==cp["parts"][n]["base_sha256"]==recipe["base_state_sha256"][n],"base state mismatch")
        ids=list(s["vertices"])
        require(list(s["vertices"].values())==parts[n]["vertices"] and [[ids.index(v) for v in f] for f in s["faces"].values()]==parts[n]["faces"],"resume design mismatch")
    receipts=[cut(states,op) for op in recipe["operations"]]
    rows={}
    for n,s in states.items():
        old=baseline[n];validate(s)
        require(old["vertices"].keys()<=s["vertices"].keys() and old["faces"].keys()<=s["faces"].keys(),"lost source ID")
        require(all(s["vertices"][v]==p for v,p in old["vertices"].items()),"original vertex moved")
        require(all(lo-1e-8<=p[i]<=hi+1e-8 for p in s["vertices"].values() for i,(lo,hi) in enumerate(recipe["envelope_m"])),"envelope exceeded")
        res=planar(s);ids=list(s["vertices"])
        parts[n]["vertices"]=list(s["vertices"].values())
        parts[n]["faces"]=[[ids.index(v) for v in f] for f in s["faces"].values()]
        rows[n]={"before_sha256":fingerprint(old),"after_sha256":fingerprint(s),"old_quads":len(old["faces"]),"new_quads":len(s["faces"]),"original_vertices_moved":0,"max_plane_residual_m":res}
    require(sum(r["new_quads"] for r in rows.values())<=recipe["max_quads"],"quad budget exceeded")
    spec["name"]=recipe["name"];spec["quad_authoring"]["asset_id"]=recipe["asset_id"];spec["quad_authoring"]["stage"]="silhouette"
    spec["quad_authoring"]["shape_hierarchy"]="SERA_SHAPE_HIERARCHY_V1";spec["clay_review"]=True
    spec["edit_session"]["parts"]={n:{"state":s,"base_sha256":fingerprint(s),"operations":[]} for n,s in states.items()}
    dest.write_text(json.dumps(spec,indent=2)+"\n")
    dest.with_suffix(".receipt.json").write_text(json.dumps({"format":FORMAT,"base_glb_sha256":recipe["base_glb_sha256"],"parts":rows,"operations":receipts,"limits":"Common-frame planar opposing faces, +Z rectangular cuts. Conservative corridor AABB, axial wall not normal thickness; no arbitrary Boolean, open notch, global collision or aesthetics guarantee."},indent=2)+"\n")

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("root",type=Path);p.add_argument("recipe",type=Path);p.add_argument("dest",type=Path)
    a=p.parse_args();prepare(a.root,json.loads(a.recipe.read_text()),a.dest)
if __name__=="__main__":main()
