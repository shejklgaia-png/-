"""ID-addressed quad editing. Operates on authoring data, not exported triangles."""
from copy import deepcopy
import hashlib
import json
import math
from quad_authoring import require, xyz, sub, cross, dot

def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True, separators=(",",":"), allow_nan=False).encode()).hexdigest()

def mean(points):
    return [sum(p[i] for p in points)/len(points) for i in range(3)]

def add(a,b):
    return [x+y for x,y in zip(a,b)]

def mul(a,s):
    return [x*s for x in a]

def unit(v):
    n=math.hypot(*v)
    require(n>1e-12,"degenerate normal")
    return mul(v,1/n)

def edge(a,b):
    return ":".join(sorted((a,b)))

def edges(faces):
    result={}
    for key, f in faces.items():
        for a,b in zip(f,f[1:]+f[:1]):
            result.setdefault(edge(a,b),[]).append((key,a,b))
    return result

def validate(s):
    v,f=s["vertices"],s["faces"]
    for keys,prefix,counter in ((v,"V","next_vertex"),(f,"F","next_face")):
        require(type(s[counter]) is int and s[counter]>=0 and all(isinstance(k,str) and k.startswith(prefix) and k[1:].isdigit() and k==prefix+str(int(k[1:])) and int(k[1:])<s[counter] for k in keys),"invalid persistent ID/counter")
    require(bool(v) and bool(f),"empty edit mesh")
    for p in v.values(): xyz(p)
    require(all(len(q)==4 and len(set(q))==4 and set(q)<=v.keys() for q in f.values()),"quad faces required")
    require(set(x for q in f.values() for x in q)==v.keys(),"loose vertices")
    require(len({tuple(sorted(q)) for q in f.values()})==len(f),"duplicate face")
    for q in f.values():
        p=[v[i] for i in q]
        for i in range(4):
            require(math.hypot(*cross(sub(p[(i+1)%4],p[i]),sub(p[(i+2)%4],p[i])))>1e-12,"degenerate corner")
    require(all(len(u)==2 and u[0][1:]==u[1][1:][::-1] for u in edges(f).values()),"closed consistently wound mesh required")
    return s

def initialize(part):
    ids=["V"+str(i) for i in range(len(part["vertices"]))]
    return validate({"vertices":dict(zip(ids,[xyz(v) for v in part["vertices"]])),
                     "faces":{"F"+str(i):[ids[j] for j in f] for i,f in enumerate(part["faces"])},
                     "next_vertex":len(ids),"next_face":len(part["faces"])})

def fresh(s,kind,value):
    counter="next_"+kind
    name=("V" if kind=="vertex" else "F")+str(s[counter])
    s[counter]+=1
    s[kind+"s" if kind=="face" else "vertices"][name]=value
    return name

def selected(s,op):
    kind=op["select"]
    ids=op["ids"]
    require(isinstance(ids,list) and bool(ids),"empty selection")
    if kind=="vertex": out=set(ids)
    elif kind=="face": out={v for f in ids for v in s["faces"][f]}
    elif kind=="edge":
        es=edges(s["faces"])
        require(all(e in es for e in ids),"unknown edge ID")
        out={v for e in ids for v in e.split(":")}
    else: raise ValueError("unknown selection")
    require(out<=s["vertices"].keys(),"unknown vertex")
    return sorted(out)

def replace_face(s,face,scale,delta):
    # Retain the central face ID. Surrounding quads receive new IDs.
    f=s["faces"][face][:]
    v=s["vertices"]
    c=mean([v[i] for i in f])
    n=[fresh(s,"vertex",add(add(c,mul(sub(v[i],c),scale)),delta)) for i in f]
    s["faces"][face]=n
    for i in range(4):
        j=(i+1)%4
        fresh(s,"face",[f[i],f[j],n[j],n[i]])

def loop_cut(s,start,fraction):
    # Closed opposite-edge strip. Reject branch/return to same face.
    es=edges(s["faces"])
    require(start in es and 0<fraction<1,"invalid loop cut")
    first=es[start][0][0]
    face,key=first,start
    strip=[]; seen=set(); oriented={}
    a,b=start.split(":")
    while True:
        require(face not in seen,"loop is not a simple closed strip")
        seen.add(face)
        f=s["faces"][face]
        i=next(i for i in range(4) if edge(f[i],f[(i+1)%4])==key)
        q=f[i:]+f[:i]
        a,b=(a,b) if (a,b)==(q[0],q[1]) else (b,a)
        require((a,b)==(q[0],q[1]),"loop direction mismatch")
        # Map the interpolation direction onto opposite edge.
        t=fraction if oriented.get(key,(a,b))==(a,b) else 1-fraction
        oriented.setdefault(key,(a,b))
        opposite=edge(q[2],q[3])
        oriented.setdefault(opposite,(q[3],q[2]) if t==fraction else (q[2],q[3]))
        strip.append((face,q,key,opposite))
        other=next(u[0] for u in es[opposite] if u[0]!=face)
        if other==first:
            require(opposite==start,"loop does not close on start edge")
            break
        face,key,a,b=other,opposite,q[3],q[2]
    # Mid-edge split avoids ambiguity on reversed strips. Non-midpoint is
    # supported only when all carried directions are consistent.
    require(fraction==0.5,"V2 closed-loop cut supports midpoint only")
    mids={}
    for _,_,k,l in strip:
        for e in (k,l):
            if e not in mids:
                mids[e]=fresh(s,"vertex",mean([s["vertices"][x] for x in e.split(":")]))
    for face,q,k,l in strip:
        a,b,c,d=q
        s["faces"][face]=[a,mids[k],mids[l],d]
        fresh(s,"face",[mids[k],b,c,mids[l]])

def apply(s,op):
    kind=op["op"]; v=s["vertices"]
    if kind=="move":
        delta=xyz(op["delta"])
        for i in selected(s,op): v[i]=add(v[i],delta)
    elif kind=="planarize":
        normal=unit(xyz(op["normal"])); origin=xyz(op["origin"])
        for i in selected(s,op): v[i]=sub(v[i],mul(normal,dot(sub(v[i],origin),normal)))
    elif kind=="mirror_pairs":
        axis=op["axis"]; require(type(axis) is int and 0<=axis<3,"axis")
        offset=float(op.get("offset",0)); require(math.isfinite(offset),"offset")
        pairs=op["pairs"]
        require(len({b for a,b in pairs})==len(pairs),"duplicate target")
        old=deepcopy(v)
        for a,b in pairs:
            v[b]=old[a][:]; v[b][axis]=2*offset-v[b][axis]
    elif kind in ("inset","extrude"):
        factor=float(op.get("scale",1))
        delta=xyz(op.get("delta",[0,0,0]))
        require(0<factor<=1 and (factor<1 or math.hypot(*delta)>1e-9),"no-op or invalid scale")
        require(kind!="inset" or factor<1,"inset must shrink")
        require(kind!="extrude" or math.hypot(*delta)>1e-9,"extrude needs delta")
        replace_face(s,op["face"],factor,delta)
    elif kind=="loop_cut":
        loop_cut(s,op["edge"],float(op.get("fraction",.5)))
    else: raise ValueError("unknown mesh operation: "+kind)
    validate(s)

def compile_session(spec,out):
    """Opt-in; edits are atomic at build level; original JSON is never overwritten."""
    cfg=spec.get("edit_session")
    if cfg is None: return spec,None
    require(spec.get("quad_authoring") is not None,"requires V1 quad geometry gate")
    require(cfg.get("format")=="SERA_MESH_EDIT_V2","unknown edit session")
    require(spec["quad_authoring"]["stage"]=="silhouette","V2 standalone checkpoint currently supports silhouette stage only")
    require(not any(k in spec for k in ("surface_authoring","mechanism_graph","hard_surface")),"V2 resume supports explicit standalone designs only")
    result=deepcopy(spec)
    states={}; history=[]; constraints={}
    parts={p["name"]:p for p in result["parts"]}
    for name,job in cfg["parts"].items():
        part=parts[name]
        require(part["shape"]=="mesh" and not part.get("cuts") and not part.get("bevel") and not part.get("cleanup_distance"),"explicit mesh without topology modifiers required")
        s=initialize(part)
        if "state" in job:
            s=validate(deepcopy(job["state"]))
            # Resume must match the supplied source state and its digest.
            require(job.get("base_sha256")==fingerprint(s),"checkpoint hash mismatch")
            require(list(s["vertices"].values())==[xyz(v) for v in part["vertices"]] and
                    [[list(s["vertices"]).index(i) for i in f] for f in s["faces"].values()]==part["faces"],"checkpoint does not match source mesh")
        elif "base_sha256" in job:
            require(job["base_sha256"]==fingerprint(s),"source mesh hash mismatch")
        if "constraints" in job:
            from constrained_edit import transaction
            s,receipt=transaction(s,job.get("operations",[]),job["constraints"],apply,validate,fingerprint)
            constraints[name]=receipt
            (out/"edit_constraints.json").write_text(json.dumps({"parts":constraints},indent=2),encoding="utf-8")
            history.append({"part":name,"operation":{"op":"constrained_transaction"},"before":receipt["before_sha256"],"after":receipt["after_sha256"],"decision":receipt["decision"]})
            require(receipt["decision"]=="committed","constraint edit rolled back: "+receipt.get("reason",""))
        else:
            for op in job.get("operations",[]):
                before=fingerprint(s)
                apply(s,op)
                history.append({"part":name,"operation":op,"before":before,"after":fingerprint(s)})
        ids=list(s["vertices"])
        part["vertices"]=list(s["vertices"].values())
        part["faces"]=[[ids.index(i) for i in f] for f in s["faces"].values()]
        states[name]=s
    require(bool(states),"no edit session parts")
    checkpoint={"format":"SERA_MESH_CHECKPOINT_V2","parts":{name:{"state":s,"base_sha256":fingerprint(s),"operations":[]} for name,s in states.items()},"history":history}
    (out/"edit_checkpoint.json").write_text(json.dumps(checkpoint,indent=2),encoding="utf-8")
    # Ready-to-reopen source, no replay of operations; keeps material/parent metadata.
    result["edit_session"]={"format":"SERA_MESH_EDIT_V2","parts":checkpoint["parts"]}
    (out/"edit_resume_design.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
    return result,states
