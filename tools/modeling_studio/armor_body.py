"""V4.2 open-bottom armor body: independent inner/outer section rails.
Restricted planar ruled profiles, explicit flat support interfaces, no CAD boolean.
All source coordinates are meters in the common frame.
"""
import math
import json
from copy import deepcopy
from itertools import combinations
from quad_authoring import require, quad_loft
from mesh_edit_session import initialize, fingerprint
from constrained_edit import measure

FORMAT="SERA_ARMOR_BODY_V42"
REPORT="SERA_ARMOR_BODY_REPORT_V42"
EPS=1e-7

def num(v):
    require(type(v) in (int,float) and math.isfinite(v),"invalid body coordinate")
    return float(v)

def bounds(v):
    return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]

def box_intersects(a,b):
    return all(min(x[1],y[1])-max(x[0],y[0])>EPS for x,y in zip(a,b))

def profile(row):
    y,l,r,z,b,cl,cr,tw,ts=map(num,[row[k] for k in
        ("y","left","right","roof","bottom","left_chamfer","right_chamfer","roof_wall","side_wall")])
    require(tw>=.001 and ts>=.001 and min(cl,cr)>=.001,"invalid thickness/chamfer")
    require(r-l>cl+cr+2*ts+.002 and z-b>max(cl,cr)+tw+.002,"collapsed cavity")
    outer=[[l,y,b],[l,y,z-cl],[l+cl,y,z],[r-cr,y,z],[r,y,z-cr],[r,y,b]]
    inner=[[l+ts,y,b],[l+ts,y,z-tw-cl],[l+ts+cl,y,z-tw],
           [r-ts-cr,y,z-tw],[r-ts,y,z-tw-cr],[r-ts,y,b]]
    return outer,inner

def shell(rows):
    require(2<=len(rows)<=32,"section count")
    rings=[]; outer_inner=[]
    for row in rows:
        o,i=profile(row)
        require(not rings or o[0][1]-rings[-1][0][1]>=.001,"ordered sections required")
        rings.append(o+list(reversed(i)));outer_inner.append((o,i))
    n=12; v=[p for ring in rings for p in ring]; f=[]
    for j in range(len(rings)-1):
        for k in range(n):
            a=j*n+k; b=j*n+(k+1)%n
            f.append([a,b,b+n,a+n])
    end=(len(rings)-1)*n
    for k in range(5):
        cap=[k,k+1,n-2-k,n-1-k]
        f.append(list(reversed(cap)))
        f.append([end+i for i in cap])
    return v,f,outer_inner

def box(bb):
    require(len(bb)==3 and all(len(r)==2 and num(r[1])-num(r[0])>=.001 for r in bb),"invalid box")
    (l,r),(a,b),(d,u)=bb
    return quad_loft([[[l,y,d],[l,y,u],[r,y,u],[r,y,d]] for y in (a,b)])

def roof_patch(sections,bb,inner,z):
    # A support must be fully contained in a single flat roof interval or
    # contiguous flat intervals. Affine section rails make endpoint checks sufficient.
    yl,yh=bb[1]; xl,xh=bb[0]; covered=0.
    for a,b in zip(sections,sections[1:]):
        p=a[1 if inner else 0]; q=b[1 if inner else 0]
        y0=p[0][1]; y1=q[0][1]; lo=max(yl,y0); hi=min(yh,y1)
        if hi<=lo: continue
        if abs(p[2][2]-z)>EPS or abs(q[2][2]-z)>EPS: return False
        for y in (lo,hi):
            t=(y-y0)/(y1-y0)
            left=p[2][0]+t*(q[2][0]-p[2][0])
            right=p[3][0]+t*(q[3][0]-p[3][0])
            if xl<left+.0005-EPS or xh>right-.0005+EPS: return False
        covered+=hi-lo
    return covered>=yh-yl-EPS

def compile_body(spec,out):
    cfg=spec["design_shell"]
    require(cfg.get("format")==FORMAT and spec.get("quad_authoring",{}).get("stage")=="silhouette","body study only")
    require(not spec.get("parts") and not spec.get("edit_session"),"standalone body input required")
    require(not any(k in spec for k in ("mechanism_graph","hard_surface","surface_authoring")),"mixed compiler input")
    require(cfg.get("frame_basis") in ("proxy","measured_reference"),"declare frame basis")
    require(cfg.get("frame_basis")=="proxy","measured frame acceptance requires a separate verified source handoff")
    env=cfg["envelope_m"]
    require(len(env)==3 and all(len(a)==2 and num(a[1])>num(a[0]) for a in env),"invalid envelope")
    parts=[]; records={}; profiles={}; roles={}; contacts=[]; seams=[]
    def add(name,material,v,f,role):
        require(isinstance(name,str) and name and name not in records and material in spec["materials"],"part name/material")
        require(all(len(q)==4 for q in f),"non-quad")
        state=initialize({"vertices":v,"faces":f})
        m=measure(state)
        require(all(q["residual_m"]<=1e-8 and q["min_signed_corner_m2"]>0 for q in m.values()),"nonplanar/folded body face: "+name)
        bb=bounds(v)
        require(all(a[0]>=b[0]-EPS and a[1]<=b[1]+EPS for a,b in zip(bb,env)),"body outside envelope: "+name)
        records[name]={"bounds_m":bb,"state_sha256":fingerprint(state),"quads":len(f),"role":role}
        roles[name]=role
        parts.append({"shape":"mesh","name":name,"material":material,"vertices":v,"faces":f})
    for s in cfg["shells"]:
        v,f,pr=shell(s["sections"])
        add(s["name"],s["material"],v,f,"shell")
        profiles[s["name"]]=pr
        records[s["name"]]["section_wall_m"]=[{"y":r["y"],"roof":r["roof_wall"],"side":r["side_wall"]} for r in s["sections"]]
    frame=cfg["frame"]; fn=frame["name"]
    v,f=box(frame["bounds_m"]);add(fn,frame["material"],v,f,"proxy_frame")
    for c in cfg.get("seams",[]):
        a,b=c["from"],c["to"]; pa,pb=profiles[a][-1],profiles[b][0]
        gap=pb[0][0][1]-pa[0][0][1]
        delta=max(math.hypot(x[0]-y[0],x[2]-y[2]) for p,q in zip(pa,pb) for x,y in zip(p,q))
        require(.001<=gap<=.008 and delta<=.0001,"discontinuous adjacent armor section")
        seams.append({"from":a,"to":b,"gap_m":gap,"profile_error_m":delta})
    for s in cfg["supports"]:
        name=s["name"];lo,hi=s["lower"],s["upper"];bb=s["bounds_m"]
        require(lo!=hi and hi in profiles and (lo==fn or lo in profiles),"support endpoint")
        v,f=box(bb)
        if lo==fn:
            fb=records[fn]["bounds_m"]
            require(abs(bb[2][0]-fb[2][1])<=EPS and all(a[0]>=b[0]-EPS and a[1]<=b[1]+EPS for a,b in zip(bb[:2],fb[:2])),"support misses frame")
        else:
            require(roof_patch(profiles[lo],bb,False,bb[2][0]),"support misses lower roof")
        require(roof_patch(profiles[hi],bb,True,bb[2][1]),"support misses upper inner roof")
        # The support fits the open cavity below the roof, avoiding both sidewalls.
        require(bb[2][0]<bb[2][1],"support height")
        add(name,s["material"],v,f,"support")
        contacts.extend([{"support":name,"target":lo,"z_m":bb[2][0]},{"support":name,"target":hi,"z_m":bb[2][1]}])
    endpoints={frozenset((c["support"],c["target"])) for c in contacts}
    for a,b in combinations(records,2):
        if frozenset((a,b)) not in endpoints:
            require(not box_intersects(records[a]["bounds_m"],records[b]["bounds_m"]),"unapproved overlap: "+a+"/"+b)
    # Every armor component must have a directed support path to the frame.
    linked={fn}
    for _ in records:
        for s in cfg["supports"]:
            if s["lower"] in linked: linked.add(s["upper"])
    require(set(profiles)<=linked,"unsupported armor")
    packet={"format":REPORT,"frame_basis":"proxy","source_sha256":fingerprint(cfg),
            "parts":records,"contacts":contacts,"seams":seams,"envelope_m":env,
            "limits":"Restricted open U-sections; analytical contact/clearance only, not real frame fit, fastener strength or motion clearance."}
    (out/"design_shell_source.json").write_text(json.dumps(cfg,indent=2),encoding="utf-8")
    (out/"design_shell_report.json").write_text(json.dumps(packet,indent=2),encoding="utf-8")
    result=deepcopy(spec);result.pop("design_shell");result["parts"]=parts
    result["edit_session"]={"format":"SERA_MESH_EDIT_V2","parts":{p["name"]:{"operations":[]} for p in parts}}
    return result,packet

def verify_body(objects,edit_report,packet,out):
    nodes={o.name:o for o in objects};rows={}
    for name,p in packet["parts"].items():
        obj=nodes[name];meta=edit_report[name]
        bb=bounds([list(v.co) for v in obj.data.vertices])
        err=max(abs(x-y) for a,b in zip(bb,p["bounds_m"]) for x,y in zip(a,b))
        res=max(q["plane_residual_m"] for q in meta["face_metrics"])
        ok=meta["state_sha256"]==p["state_sha256"] and err<=1e-6 and res<=1e-5 and len(obj.data.polygons)==p["quads"] and all(len(q.vertices)==4 for q in obj.data.polygons)
        rows[name]={"passed":ok,"bounds_m":bb,"max_bounds_error_m":err,"max_plane_residual_m":res,"quads":len(obj.data.polygons)}
    ok=all(p["passed"] for p in rows.values())
    result={"passed":ok,"parts":rows,"design_contacts":packet["contacts"],"design_seams":packet["seams"],
            "contact_evidence":"Analytical design contacts bound to actual mesh ID/coordinate verification; not physical or dynamic validation.",
            "frame_basis":"proxy","visual_review":"pending"}
    (out/"design_shell_actual.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
    require(ok,"actual body verification failed")
