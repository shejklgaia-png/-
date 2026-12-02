"""V5 calibrated three-view reconstruction, authored correspondence and all-quad topology.
No automatic image semantic recognition. Benchmarks with known correspondence are not
evidence of reconstructing arbitrary concept art.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,digest
from mesh_edit_session import initialize,fingerprint,validate,edges
from aperture_edit import volume
from constrained_edit import measure
from production_gate import base

FORMAT="SERA_ORTHOGRAPHIC_V5"
AXES={"front":((0,1),(2,-1)),"right":((1,1),(2,-1)),"top":((0,1),(1,-1))}
def read(p):return json.loads(p.read_text())
def write(p,obj):p.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+"\n")
def solve(part,views,grid_m=0):
    points=part["points"];ids=list(points);faces=part["faces"]
    require(4<=len(ids)<=10000 and all(len(f)==4 and len(set(f))==4 and set(f)<=points.keys() for f in faces),"explicit quad topology required")
    require({"front","right"}<=set(views)<=set(AXES),"front/right calibration required; top optional")
    parent={(v,a):(v,a) for v in ids for a in range(3)}
    def root(x):
        while parent[x]!=x:
            parent[x]=parent[parent[x]];x=parent[x]
        return x
    for group in part.get("equal_coordinates",[]):
        a=group["axis"];vs=group["points"]
        require(a in (0,1,2) and len(set(vs))>=2 and set(vs)<=points.keys(),"equality group")
        for v in vs[1:]:parent[root((v,a))]=root((vs[0],a))
    terms={};locks={};observed=set()
    for v,obs in points.items():
        require(set(obs)<=views.keys(),"unknown view")
        for name,p in obs.items():
            c=views[name];s=c["px_per_m"];o=c["origin_px"];w=p.get("weight",1)
            require(s>0 and w>0 and all(math.isfinite(x) for x in (*o,s,w,*p["xy_px"])),"invalid calibration or observation")
            for j,(a,sign) in enumerate(AXES[name]):
                value=sign*(p["xy_px"][j]-o[j])/s
                terms.setdefault(root((v,a)),[]).append((value,w*s*s));observed.add((v,a))
    for v,fix in part.get("fixed",{}).items():
        for a,val in fix.items():
            a=int(a);r=root((v,a));require(math.isfinite(val) and (r not in locks or abs(locks[r]-val)<1e-10),"conflicting fixed coordinate");locks[r]=val
    solved={};sources={}
    require(0<=grid_m<=.0001,"quantization grid")
    for v in ids:
        xyz=[];source=[]
        for a in range(3):
            r=root((v,a));t=terms.get(r,[])
            require(r in locks or t,"underdetermined coordinate "+v)
            x=locks[r] if r in locks else sum(p*w for p,w in t)/sum(w for p,w in t)
            if grid_m and r not in locks:x=round(x/grid_m)*grid_m
            xyz.append(x);source.append("fixed" if r in locks else "observed" if (v,a) in observed else "shared_coordinate")
        solved[v]=xyz;sources[v]=source
    residual=[]
    for v,obs in points.items():
        for name,p in obs.items():
            c=views[name];uv=[c["origin_px"][j]+sign*solved[v][a]*c["px_per_m"] for j,(a,sign) in enumerate(AXES[name])]
            err=math.dist(uv,p["xy_px"]);require(err<=c["max_error_px"],"inconsistent observation "+v+"/"+name)
            residual.append({"point":v,"view":name,"error_px":err})
    ix={v:i for i,v in enumerate(ids)}
    state=initialize({"vertices":list(solved.values()),"faces":[[ix[v] for v in f] for f in faces]})
    m=measure(state)
    require(volume(state)>0 and all(q["residual_m"]<=1e-7 and q["min_signed_corner_m2"]>0 for q in m.values()),"nonplanar or folded solved quad")
    known={frozenset((a,b)) for f in faces for a,b in zip(f,f[1:]+f[:1])}
    lines=part.get("feature_lines",[])
    require(all(len(l)>=2 and all(frozenset((a,b)) in known for a,b in zip(l,l[1:])) for l in lines),"feature line must follow real edges")
    return state,{"point_ids":ids,"coordinate_sources":sources,"observations":residual,"max_input_error_px":max((x["error_px"] for x in residual),default=0),"feature_lines":lines,"state_sha256":fingerprint(state),"quad_count":len(faces)}

def benchmark(root,out):
    e,rows=base(root);require(e["asset_id"]=="v46-forearm-r7-mechanism-study","wrong benchmark source")
    require(e["files"]["model.glb"]=="53e300874df37f41e8b179c92b02931b221afabc43e2c8f10a0b794a6a696b42","wrong benchmark GLB")
    cp=read(root/"edit_checkpoint.json");spec=read(root/"edit_resume_design.json")
    for n in ("edit_checkpoint.json","edit_resume_design.json",*("edit_views/"+v+".json" for v in AXES)):require(n in e["files"],"unsealed input")
    pro=read(root/"projections.json")
    cfg={"format":FORMAT,"reference_kind":"controlled_known_correspondence","reference_glb_sha256":e["files"]["model.glb"],"reference_evidence_sha256":digest(root/"quad_evidence.json"),"views":{},"parts":[],"grid_m":.000001}
    for v in AXES:
        c=pro[v];require(c["resolution"]==512 and all(abs(x)<1e-8 for x in c["target"]),"benchmark calibration changed")
        cfg["views"][v]={"origin_px":[256,256],"px_per_m":512/c["ortho_scale"],"max_error_px":.01}
    obs={v:read(root/"edit_views"/(v+".json")) for v in AXES}
    for n,rec in cp["parts"].items():
        s=rec["state"];validate(s);require(fingerprint(s)==rec["base_sha256"],"source checkpoint mismatch")
        groups=[]
        for a in range(3):
            grouped={}
            for v,p in s["vertices"].items():grouped.setdefault(round(p[a],9),[]).append(v)
            groups.extend({"axis":a,"points":vs} for vs in grouped.values() if len(vs)>1)
        # Known topology and corresponding projections, including hidden vertices, are deliberately supplied.
        # Original XYZ values are NOT passed as observations or fixed coordinates.
        lines=[list(k.split(":")) for k in edges(s["faces"])]
        cfg["parts"].append({"name":n,"points":{v:{view:{"xy_px":obs[view][n]["vertex"][v][:2]} for view in AXES} for v in s["vertices"]},"faces":list(s["faces"].values()),"equal_coordinates":groups,"feature_lines":lines})
    write(out,cfg)

def prepare(reference,template,output):
    cfg=read(reference);require(cfg["format"]==FORMAT,"reference format")
    spec=read(template);parts={p["name"]:p for p in spec["parts"]}
    require(set(parts)=={p["name"] for p in cfg["parts"]},"part coverage")
    reports={};states={}
    for p in cfg["parts"]:
        n=p["name"];s,r=solve(p,cfg["views"],cfg.get("grid_m",0));ids=list(s["vertices"])
        parts[n]["vertices"]=list(s["vertices"].values());parts[n]["faces"]=[[ids.index(v) for v in f] for f in s["faces"].values()]
        require(parts[n]["shape"]=="mesh" and set(parts[n])<={"name","shape","vertices","faces","material"},"common-frame mesh only")
        states[n]={"state":s,"base_sha256":fingerprint(s),"operations":[]};reports[n]=r
    spec["name"]="Modesta V5 orthographic reconstruction - "+cfg["reference_kind"]
    spec["quad_authoring"]["asset_id"]="v5-"+cfg["reference_kind"].replace("_","-")
    spec["quad_authoring"]["stage"]="silhouette";spec["quad_authoring"]["shape_hierarchy"]="SERA_SHAPE_HIERARCHY_V1"
    spec["edit_session"]["parts"]=states
    write(output,spec)
    write(output.with_suffix(".receipt.json"),{"format":FORMAT,"reference_sha256":digest(reference),"reference_kind":cfg["reference_kind"],"parts":reports,"limits":"Authored correspondence, topology and equality groups. No automatic image reading or visual approval."})

def review(reference,source,target,receipt):
    from PIL import Image,ImageChops
    cfg=read(reference);rec=read(receipt)
    se,_=base(source);te,_=base(target)
    require(cfg["reference_glb_sha256"]==se["files"]["model.glb"] and cfg["reference_evidence_sha256"]==digest(source/"quad_evidence.json"),"reference changed")
    require(rec["reference_sha256"]==digest(reference),"receipt/reference mismatch")
    actual=read(target/"edit_actual_mesh.json")["parts"]
    require(set(actual)==set(rec["parts"]) and all(actual[n]["state_sha256"]==r["state_sha256"] for n,r in rec["parts"].items()),"actual reconstructed mesh mismatch")
    views={};out=target/"orthographic_review";out.mkdir(exist_ok=False)
    cameras=[read(p/"projections.json") for p in (source,target)]
    for view in (*AXES,"back_3q"):
        a,b=[c[view] for c in cameras]
        require(a["resolution"]==b["resolution"] and abs(a["ortho_scale"]-b["ortho_scale"])<1e-7 and math.dist(a["target"],b["target"])<1e-7 and math.dist(a["camera_rotation"],b["camera_rotation"])<2e-6,"camera mismatch")
        im=[Image.open(p/(view+".png")).convert("RGBA").getchannel("A").point(lambda x:255 if x>=128 else 0) for p in (source,target)]
        require(im[0].size==im[1].size,"image size")
        both=ImageChops.darker(*im);missing=ImageChops.subtract(*im);extra=ImageChops.subtract(*im[::-1]);count=lambda x:x.histogram()[255]
        union=count(ImageChops.lighter(*im));require(union>0,"empty mask")
        Image.merge("RGB",(ImageChops.lighter(both,missing),both,ImageChops.lighter(both,extra))).save(out/(view+"_overlay.png"))
        s,t=[read(p/"edit_views"/(view+".json")) for p in (source,target)]
        errors=[];angles=[]
        for n,r in rec["parts"].items():
            mp=dict(zip(r["point_ids"],["V"+str(i) for i in range(len(r["point_ids"]))]))
            def pt(d,k):return d[n]["vertex"][k][:2]
            for v,k in mp.items():errors.append(math.dist(pt(s,v),pt(t,k)))
            for line in r["feature_lines"]:
                for v,w in zip(line,line[1:]):
                    p,q=pt(s,v),pt(s,w);u,z=pt(t,mp[v]),pt(t,mp[w])
                    x=[q[i]-p[i] for i in range(2)];y=[z[i]-u[i] for i in range(2)]
                    l=math.hypot(*x)*math.hypot(*y)
                    if math.hypot(*x)>=2 and math.hypot(*y)>=2:angles.append(math.degrees(math.acos(max(-1,min(1,sum(a*b for a,b in zip(x,y))/l)))))
        views[view]={"held_out":view not in AXES,"iou":count(both)/union,"missing_px":count(missing),"extra_px":count(extra),"point_count":len(errors),"max_point_error_px":max(errors),"rms_point_error_px":math.sqrt(sum(x*x for x in errors)/len(errors)),"edge_angle_count":len(angles),"max_edge_angle_error_deg":max(angles,default=0)}
    write(out/"report.json",{"format":FORMAT,"reference_kind":cfg["reference_kind"],"source_glb_sha256":se["files"]["model.glb"],"target_glb_sha256":te["files"]["model.glb"],"views":views,"controlled_benchmark_passed":all(v["iou"]>=.98 and v["max_point_error_px"]<=.1 and v["max_edge_angle_error_deg"]<=.25 for v in views.values()),"limits":"Alpha silhouettes and projected known correspondences; hidden vertices included, not independent art or visibility proof. Held-out angle is from the same known model. Actual user concept art untested."})

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("command",choices=("benchmark","prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    {"benchmark":benchmark,"prepare":prepare,"review":review}[a.command](*a.paths)
if __name__=="__main__":main()
