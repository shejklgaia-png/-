"""V5.3R2: reusable role-based composite assembly compiler and evidence audit.
Authored observations, feature requirements and geometry parameters are explicit.
No automatic semantics, strength, kinematics or general interference guarantees.
"""
import argparse,json,math,re
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,quad_loft,sub,cross,dot,digest
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from shape_router import surface
from production_gate import base
from orthographic_v5 import write
FORMAT="SERA_COMPOUND_ROUTER_V53R2"
METHODS={"shaft":{"stepped_solid"},"bearing":{"profile_ring"},"accent":{"profile_ring"},
         "support":{"section_loft","surface_shell"},"armor":{"surface_shell"},
         "housing":{"profile_ring","stepped_solid","section_loft","surface_shell"}}
EPS=1e-8

def basis(axis,t,u,v):
    return (t,u,v) if axis=="X" else (v,t,u) if axis=="Y" else (u,v,t)

def profile_mesh(g,closed):
    axis=g["axis"];c=g["center_m"];n=g["sides"];phase=g.get("phase_deg",0)
    require(axis in ("X","Y","Z") and len(c)==3 and type(n) is int and 8<=n<=24 and n%2==0,"profile axis/sides")
    points=g["profile_m"]
    require(3<=len(points)<=32 and all(len(p)==2 and all(math.isfinite(x) for x in p) and p[1]>=.001 for p in points),"profile")
    require(len({tuple(p) for p in points})==len(points),"duplicate profile point")
    if not closed:
        require(all(a[0]<=b[0] for a,b in zip(points,points[1:])) and points[-1][0]>points[0][0],"solid axial order")
        require(len(set(p[1] for p in points))>=2,"shaft must have a meaningful axial step")
    else:
        require(len(points)>=4,"ring needs closed section")
        # Reject non-neighboring 2D edge intersections, including touching.
        def orient(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        def hits(a,b,c,d):
            if any(max(min(a[i],b[i]),min(c[i],d[i]))>min(max(a[i],b[i]),max(c[i],d[i]))+1e-12 for i in range(2)):return False
            return orient(a,b,c)*orient(a,b,d)<=1e-24 and orient(c,d,a)*orient(c,d,b)<=1e-24
        for i in range(len(points)):
            for j in range(i+1,len(points)):
                if j==i+1 or (i==0 and j==len(points)-1):continue
                require(not hits(points[i],points[(i+1)%len(points)],points[j],points[(j+1)%len(points)]),"self-crossing profile")
    rings=[]
    for t,r in points:
        rings.append([[a+b for a,b in zip(c,basis(axis,t,r*math.cos(math.radians(phase)+2*math.pi*i/n),r*math.sin(math.radians(phase)+2*math.pi*i/n)))] for i in range(n)])
    if not closed:return quad_loft(rings)
    v=[p for row in rings for p in row];f=[]
    for j in range(len(rings)):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n;k=(j+1)%len(rings)
            f.append([a,b,k*n+(i+1)%n,k*n+i])
    return v,f

def box(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def face_normal(f,v):
    a,b,c=[v[i] for i in f[:3]];n=cross(sub(b,a),sub(c,a));return [x/math.hypot(*n) for x in n]
def containment(q,p,axis):
    # q is a convex polygon in the same coordinate plane as p.
    dims=[i for i in range(3) if i!=axis]
    xy=lambda v:[v[i] for i in dims]
    r=[xy(x) for x in p]
    area=sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(r,r[1:]+r[:1]))
    sign=1 if area>0 else -1
    return all(sign*((b[0]-a[0])*(x[1]-a[1])-(b[1]-a[1])*(x[0]-a[0]))>=-1e-9
               for a,b in zip(r,r[1:]+r[:1]) for x in map(xy,q))
def plane_mate(a,b,relation):
    axis=relation["axis"];at=relation["coordinate_m"]
    require(axis in (0,1,2),"contact plane axis")
    def faces(part):
        v=part["vertices"];return [(i,[v[j] for j in f],face_normal(f,v)) for i,f in enumerate(part["faces"])
             if all(abs(v[j][axis]-at)<=EPS for j in f)]
    left,right=faces(a),faces(b);require(left and right,"no matching planar interface")
    matched=[]
    for i,q,n in left:
        for j,p,m in right:
            if dot(n,m)<-.999999 and containment(q,p,axis):
                matched.append([i,j]);break
    require(len(matched)==len(left),"contact footprint not contained in opposite face")
    return {"kind":"plane_mate","matches":matched,"coordinate_m":at,"limits":"Exact authored face containment; physical fastening and load unverified."}
def radius_at(profile,t,closed):
    segments=list(zip(profile,profile[1:]+(profile[:1] if closed else [])))
    values=[]
    for (x,r),(y,s) in segments:
        if min(x,y)-EPS<=t<=max(x,y)+EPS:
            if abs(y-x)<EPS:values.extend([r,s])
            else:values.append(r+(s-r)*max(0,min(1,(t-x)/(y-x))))
    require(values,"radial profile interval")
    return values
def coaxial(a,b,relation):
    # Solid A, annular B, identical axis/center/faceting. At every breakpoint
    # the radius difference is bounded conservatively; between breakpoints linear.
    ga,gb=a["geometry"],b["geometry"];pa,pb=ga["profile_m"],gb["profile_m"]
    require(a["method"]=="stepped_solid" and b["method"]=="profile_ring","coaxial role order")
    require(all(ga.get(k,0)==gb.get(k,0) for k in ("axis","center_m","sides","phase_deg")),"coaxial basis mismatch")
    lo=max(min(x for x,r in pa),min(x for x,r in pb));hi=min(max(x for x,r in pa),max(x for x,r in pb))
    require(hi-lo>=.001,"no axial overlap")
    stations=sorted({lo,hi,*[x for x,r in pa+pb if lo<x<hi]})
    clearance=min(min(radius_at(pb,t,True))-max(radius_at(pa,t,False)) for t in stations)
    actual=clearance*math.cos(math.pi/ga["sides"])
    require(.0001<=relation["min_clearance_m"]<=.005 and actual>=relation["min_clearance_m"]-EPS,"coaxial clearance below target")
    return {"kind":"coaxial_clearance","axial_overlap_m":hi-lo,"minimum_facet_normal_clearance_m":actual,"stations_m":stations,"limits":"Static aligned polygonal radial clearance only."}

def compile_assembly(cfg):
    require(cfg["format"]==FORMAT and re.fullmatch("[0-9a-f]{64}",cfg["source_sha256"]) and cfg["knowledge_ids"],"source contract")
    require(cfg["reference_kind"]=="manual_concept_trace" and len(set(cfg["views"]))>=2 and cfg["scale_assumption"],"explicit reference calibration")
    nodes={p["name"]:p for p in cfg["components"]}
    require(len(nodes)==len(cfg["components"]) and 2<=len(nodes)<=64,"unique component names")
    roles={p["role"] for p in nodes.values()}
    require(set(cfg["required_roles"])<=roles and len(set(cfg["required_roles"]))>=2,"required structural roles absent")
    used_methods=set(p["method"] for p in nodes.values())
    require(len(used_methods)>=2,"single primitive method is not a composite")
    features={}
    for feature in cfg["features"]:
        fid=feature["id"]
        require(fid not in features and feature["observation"] and feature["basis"] in ("visible","inferred") and feature["view"] in cfg["views"],"feature provenance")
        require(feature["components"] and set(feature["components"])<=nodes.keys(),"unmapped feature")
        features[fid]=feature
    require(len(features)>=3 and any(x["basis"]=="visible" for x in features.values()),"insufficient visible feature contract")
    spec={"format":"SERA_MODELING_STUDIO_V1","name":cfg["name"],"materials":cfg["materials"],"parts":[],
          "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":cfg["asset_id"],"stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
          "edit_session":{"format":"SERA_MESH_EDIT_V2","parts":{}},"clay_review":True,"review_resolution":512,"review_cameras":cfg["review_cameras"]}
    records={};meshes={};total=0
    for n,p in nodes.items():
        method=p["method"];g=p["geometry"];mat=p["material"]
        require(method in METHODS.get(p["role"],set()) and mat in cfg["materials"],"role/method/material")
        require(p["purpose"] and p["inferences"] and p["observed"] and all(o["view"] in cfg["views"] and o["detail"] for o in p["observed"]),"component evidence/inference required")
        require(any(n in f["components"] for f in features.values()),"component has no feature mapping")
        diagnostic={}
        if method in ("stepped_solid","profile_ring"):v,f=profile_mesh(g,method=="profile_ring")
        elif method=="section_loft":v,f=quad_loft(g["rings_m"])
        elif method=="surface_shell":v,f,diagnostic=surface(n,p,g,mat,cfg)
        else:raise ValueError("unsupported method")
        s=initialize({"vertices":v,"faces":f});res=planar(s);require(volume(s)>0,"nonpositive volume "+n)
        require(all(lo-EPS<=q[i]<=hi+EPS for q in v for i,(lo,hi) in enumerate(cfg["envelope_m"])),"envelope "+n)
        require(len(f)<=p["max_quads"],"part budget "+n);total+=len(f)
        mesh={"name":n,"shape":"mesh","material":mat,"vertices":v,"faces":f};meshes[n]=mesh;spec["parts"].append(mesh)
        spec["edit_session"]["parts"][n]={"state":s,"base_sha256":fingerprint(s),"operations":[]}
        records[n]={"method":method,"role":p["role"],"quads":len(f),"state_sha256":fingerprint(s),"bounds_m":box(v),"max_plane_residual_m":res,**diagnostic}
    require(total<=cfg["max_quads"],"total budget")
    connections=[];links={n:set() for n in nodes}
    for rel in cfg["relations"]:
        a,b=rel["a"],rel["b"];require(a in nodes and b in nodes and a!=b and rel["purpose"],"relation endpoints")
        if rel["kind"]=="plane_mate":r=plane_mate(meshes[a],meshes[b],rel)
        elif rel["kind"]=="coaxial_clearance":r=coaxial(nodes[a],nodes[b],rel)
        else:raise ValueError("unknown relation")
        links[a].add(b);links[b].add(a);connections.append({**rel,"measurement":r})
    reached={cfg["root"]};require(reached<=nodes.keys(),"invalid root")
    for _ in nodes:reached|={b for a in reached for b in links[a]}
    require(reached==set(nodes),"disconnected assembly")
    return spec,{"format":FORMAT,"asset_id":cfg["asset_id"],"source_sha256":cfg["source_sha256"],"config_sha256":fingerprint(cfg),"parts":records,
        "feature_contract":features,"connections":connections,"role_coverage":sorted(roles),"methods":sorted(used_methods),
        "status":"geometry_candidate_only","limits":"Explicit authored decomposition, inferred hidden geometry; interfaces are analytical, not physical or dynamic approval. No numerical score alone approves aesthetics."}

def isolated_baseline(root,cfg,dest):
    e,rows=base(root);require(e["files"]["model.glb"]==cfg["baseline_glb_sha256"],"wrong baseline")
    require("edit_resume_design.json" in e["files"],"unsealed baseline design")
    spec=json.loads((root/"edit_resume_design.json").read_text())
    n=cfg["baseline_part"];spec["parts"]=[p for p in spec["parts"] if p["name"]==n]
    require(len(spec["parts"])==1,"missing baseline part")
    spec["edit_session"]["parts"]={n:spec["edit_session"]["parts"][n]}
    spec["quad_authoring"]["asset_id"]=cfg["asset_id"]+"-baseline"
    spec["review_cameras"]=cfg["review_cameras"];spec["review_resolution"]=512
    spec["name"]="Isolated verified V5.3 baseline / fixed crop"
    write(dest,spec)

def compare(cfg,old,new,receipt):
    from PIL import Image,ImageChops,ImageDraw
    be,br=base(old);ne,nr=base(new)
    require(be["asset_id"]==cfg["asset_id"]+"-baseline" and ne["asset_id"]==cfg["asset_id"],"comparison identity")
    require(receipt["config_sha256"]==fingerprint(cfg),"stale receipt")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(receipt["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in receipt["parts"].items()),"actual mesh mismatch")
    pro=[json.loads((p/"projections.json").read_text()) for p in (old,new)]
    result={};out=new/"compound_review";out.mkdir(exist_ok=False)
    for view,trace in cfg["traces"].items():
        p,q=[a[view] for a in pro]
        require(p["resolution"]==q["resolution"]==512 and abs(p["ortho_scale"]-q["ortho_scale"])<1e-7 and math.dist(p["target"],q["target"])<1e-7 and math.dist(p["camera_rotation"],q["camera_rotation"])<2e-6,"camera mismatch")
        origin=trace["target_px"];scale=512*cfg["pixel_scale_m"]/p["ortho_scale"]
        mask=Image.new("L",(512,512));draw=ImageDraw.Draw(mask)
        draw.polygon([(round(256+(x-origin[0])*scale),round(256+(y-origin[1])*scale)) for x,y in trace["outline_px"]],fill=255)
        mask.save(out/(view+"_trace.png"));scores={}
        for key,root in (("baseline",old),("candidate",new)):
            im=Image.open(root/(view+".png")).convert("RGBA").getchannel("A").point(lambda v:255 if v>=128 else 0)
            both=ImageChops.darker(mask,im);miss=ImageChops.subtract(mask,im);extra=ImageChops.subtract(im,mask);cnt=lambda i:i.histogram()[255]
            Image.merge("RGB",(ImageChops.lighter(both,miss),both,ImageChops.lighter(both,extra))).save(out/(view+"_"+key+"_overlay.png"))
            scores[key]={"iou":cnt(both)/cnt(ImageChops.lighter(mask,im)),"missing_px":cnt(miss),"extra_px":cnt(extra)}
        result[view]={**scores,"delta_iou":scores["candidate"]["iou"]-scores["baseline"]["iou"]}
    # Explicit local comparison; no automatic visual pass.
    write(out/"report.json",{"format":FORMAT,"reference_sha256":cfg["source_sha256"],"baseline_glb_sha256":be["files"]["model.glb"],"candidate_glb_sha256":ne["files"]["model.glb"],"views":result,
      "all_views_improved":all(v["delta_iou"]>0 for v in result.values()),"visual_approval":"pending","limits":"Approximate human-traced local silhouette. It does not prove surface fidelity, dynamic fit or mechanical strength."})

def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("compile","baseline","compare"));p.add_argument("config",type=Path);p.add_argument("paths",nargs="+",type=Path);a=p.parse_args();cfg=json.loads(a.config.read_text())
    if a.command=="compile":
        spec,receipt=compile_assembly(cfg);write(a.paths[0],spec);write(a.paths[0].with_suffix(".receipt.json"),receipt)
    elif a.command=="baseline":isolated_baseline(a.paths[0],cfg,a.paths[1])
    else:compare(cfg,a.paths[0],a.paths[1],json.loads(a.paths[2].read_text()))
if __name__=="__main__":main()
