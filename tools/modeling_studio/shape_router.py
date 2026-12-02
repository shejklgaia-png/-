"""V5.2/V5.3 evidence-aware concept interpretation and executable shape routing.
Human/AI supplies semantic annotations and visible correspondence; pixels provide cues,
not CAD truth. No default loft fallback; unresolved or conflicting parts are held.
"""
import argparse,json,math,re
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,quad_loft,digest,sub,cross,dot
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from surface_authoring import compile_surfaces
from mechanism_first import annulus
from orthographic_v5 import write
FORMAT="SERA_SHAPE_ROUTER_V53"
ROUTES={"joint":("rotational_solid","annulus"),"panel":("surface_shell",),
        "housing":("section_loft",),"unknown":()}
def point(p):
    require(isinstance(p,list) and len(p)==2 and all(type(x) in (int,float) and math.isfinite(x) for x in p),"pixel coordinates")
    return p
def angle(p,q):
    return math.degrees(math.atan2(q[1]-p[1],q[0]-p[0]))%180
def angle_diff(a,b):
    return abs((a-b+90)%180-90)
def lines_report(lines):
    out=[]
    for line in lines:
        a,b=map(point,line["points_px"])
        require(math.dist(a,b)>=3,"short line")
        out.append({"id":line["id"],"view":line["view"],"kind":line["kind"],
                    "angle_deg":angle(a,b),"length_px":math.dist(a,b),"basis":line["basis"]})
    return out
def plan(cfg):
    require(cfg["format"]==FORMAT and re.fullmatch("[0-9a-f]{64}",cfg["source_sha256"]),"source identity")
    require(cfg["reference_kind"] in ("manual_concept_trace","calibrated_drawing","controlled"),"reference kind")
    require(cfg["pixel_scale_m"]>0 and cfg["asset_id"] and cfg["knowledge_ids"],"scale and knowledge required")
    cues={r["id"]:r for r in cfg["cues"]};require(len(cues)==len(cfg["cues"]),"duplicate ROI")
    result={};names=set()
    for p in cfg["parts"]:
        name=p["name"];require(name not in names,"duplicate part");names.add(name)
        require(p["role"] in ROUTES and p["observed"] and p["inferred"] is not None,"role and provenance")
        require(all(o["view"] in ("front","right","back","top") and str(o["detail"]).strip() for o in p["observed"]),"observations")
        views={o["view"] for o in p["observed"]}
        ids=p["cue_regions"];require(set(ids)<=cues.keys(),"missing ROI")
        require(all(cues[i]["view"] in views for i in ids),"ROI view not observed")
        ls=lines_report(p.get("feature_lines",[]))
        require(len({l["id"] for l in ls})==len(ls) and all(l["view"] in views and l["basis"] in ("manual_visible_trace","pixel_candidate") for l in ls),"feature metadata")
        circle_candidates=[(i,c) for i in ids for c in cues[i]["circles"] if c["edge_support"]>=.7]
        line_candidates=[(i,l) for i in ids for l in cues[i]["lines"] if l["length_px"]>=8]
        matched=[]
        for l in ls:
            for i,c in line_candidates:
                if cues[i]["view"]!=l["view"]:continue
                a,b=map(point,c["points_px"])
                # Direction + spatial proximity of segment midpoints to authored segment.
                manual=next(x for x in p["feature_lines"] if x["id"]==l["id"])
                u,v=manual["points_px"];mid=[(a[j]+b[j])/2 for j in range(2)]
                d=[v[j]-u[j] for j in range(2)];t=max(0,min(1,sum((mid[j]-u[j])*d[j] for j in range(2))/sum(x*x for x in d)))
                dist=math.dist(mid,[u[j]+t*d[j] for j in range(2)])
                if angle_diff(l["angle_deg"],angle(a,b))<=12 and dist<=10:
                    matched.append({"feature":l["id"],"roi":i,"angle_delta_deg":angle_diff(l["angle_deg"],angle(a,b)),"distance_px":dist})
                    break
        role=p["role"];g=p.get("geometry",{});route=None;block=[]
        if len(views)<2:block.append("two observed directions required")
        if p.get("contradictions"):block.append("unresolved conflicting observations")
        if not p.get("inferred") and cfg["reference_kind"]!="controlled":block.append("declare unobserved geometry, or justify absence")
        if role=="joint":
            if not circle_candidates:block.append("strong circular cue missing")
            if g.get("axis") not in ("X","Y","Z"):block.append("axis unresolved")
            if not all(k in g for k in ("center_m","outer_radius_m","depth_m","sides")):block.append("rotational dimensions missing")
            # Drawn ring/emission is not evidence of a through bore.
            if p.get("bore_confirmed") is True:
                if not any(o.get("through_bore") is True for o in p["observed"]) or "inner_radius_m" not in g or g.get("axis")=="Z":block.append("bore evidence or supported axis missing")
                route="annulus"
            else:route="rotational_solid"
        elif role=="panel":
            if not matched:block.append("no locally corroborated feature line")
            if not all(k in g for k in ("outer_vertices_m","faces","inner_vertices_m","feature_edges")):block.append("surface network missing")
            route="surface_shell"
        elif role=="housing":
            if not matched:block.append("no corroborated linear feature")
            if "rings_m" not in g:block.append("section geometry missing")
            route="section_loft"
        else:block.append("semantic role unresolved")
        if route not in ROUTES[role]:block.append("no compatible method")
        # A proposed operation from later stage must not be guessed or implicitly run.
        deferred=p.get("later_features",[])
        require(all(x in ("connected_relief","aperture","blind_pocket","mechanism_envelope") for x in deferred),"unknown deferred operation")
        result[name]={"role":role,"observed_views":sorted(views),"observed":p["observed"],"inferred":p["inferred"],
                      "circle_candidates":[{"roi":i,**c} for i,c in circle_candidates],"features":ls,"matched_lines":matched,
                      "proposed_route":route,"selected_route":None if block else route,"blockers":block,
                      "later_operations":deferred,"geometry_basis":"authored dimensions; pixel cues do not prove topology",
                      "status":"hold" if block else "candidate"}
    return {"format":FORMAT,"source_sha256":cfg["source_sha256"],"input_sha256":fingerprint(cfg),"parts":result,
            "limits":"Rule-based candidate selection on authored semantic regions; not automatic part segmentation, physical inference or visual approval."}
def rotational(g):
    c=g["center_m"];r=g["outer_radius_m"];d=g["depth_m"];n=g["sides"];ax=g["axis"]
    require(len(c)==3 and 0<r<=.5 and 0<d<=1 and type(n) is int and 8<=n<=24 and n%2==0,"rotational dimensions")
    rings=[]
    for t in (-d/2,d/2):
        ring=[]
        for i in range(n):
            a=2*math.pi*i/n;u=r*math.cos(a);v=r*math.sin(a)
            p=(t,u,v) if ax=="X" else (v,t,u) if ax=="Y" else (u,v,t)
            ring.append([x+y for x,y in zip(c,p)])
        rings.append(ring)
    return quad_loft(rings)
def surface(name,p,g,mat,cfg):
    outer=g["outer_vertices_m"];inner=g["inner_vertices_m"];faces=g["faces"]
    require(set(outer)==set(inner) and all(len(f)==4 for f in faces),"all-quad outer/inner network")
    coords={**outer,**{"inner_"+k:v for k,v in inner.items()}}
    known={frozenset((a,b)) for f in faces for a,b in zip(f,f[1:]+f[:1])}
    require(all(len(e)==2 and frozenset(e) in known for e in g["feature_edges"]),"feature edge not on authored face")
    # Explicit normal directions are recorded, not inferred from shaded pixels.
    normals=[]
    for f in faces:
        a,b,c=[outer[v] for v in f[:3]];n=cross(sub(b,a),sub(c,a));length=math.hypot(*n)
        require(length>1e-12,"degenerate primary plane")
        normals.append({"face":f,"normal":[v/length for v in n]})
    views=sorted({o["view"] for o in p["observed"]})
    spec={"parts":[],"materials":cfg["materials"],"surface_authoring":{"format":"SERA_SURFACE_AUTHORING_V1","stage":"primary","reference":cfg["source_sha256"],"views":views,"vertices":coords,"patches":[{"name":name,"material":mat,"reason":"primary planes and shared authored feature edges","evidence":views,"faces":faces,"inner":{k:"inner_"+k for k in outer},"mode":"shell"}]}}
    out,rep=compile_surfaces(spec)
    part=out["parts"][0]
    return part["vertices"],part["faces"],{"primary_planes":normals,"feature_edges":g["feature_edges"],"surface_report":rep}
def compile_design(cfg,decision):
    require(decision["input_sha256"]==fingerprint(cfg),"stale plan")
    spec={"format":"SERA_MODELING_STUDIO_V1","name":cfg["name"],"materials":cfg["materials"],"parts":[],
          "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":cfg["asset_id"],"stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
          "edit_session":{"format":"SERA_MESH_EDIT_V2","parts":{}},"clay_review":True,"review_resolution":512,"review_cameras":cfg["review_cameras"]}
    receipt={};total=0
    for p in cfg["parts"]:
        n=p["name"];route=decision["parts"][n]["selected_route"];g=p.get("geometry",{});mat=p["material"]
        if route is None:continue
        require(mat in cfg["materials"],"material unknown")
        diagnostics={}
        if route=="rotational_solid":v,f=rotational(g)
        elif route=="annulus":v,f=annulus(g["axis"],g["center_m"],g["outer_radius_m"],g["inner_radius_m"],g["depth_m"],g["sides"])
        elif route=="surface_shell":v,f,diagnostics=surface(n,p,g,mat,cfg)
        elif route=="section_loft":v,f=quad_loft(g["rings_m"])
        else:raise ValueError("unimplemented route")
        s=initialize({"vertices":v,"faces":f});res=planar(s);require(volume(s)>0,"nonpositive volume "+n)
        require(all(lo-1e-8<=q[i]<=hi+1e-8 for q in v for i,(lo,hi) in enumerate(cfg["envelope_m"])),"envelope exceeded "+n)
        require(len(f)<=p["max_quads"],"part quad budget "+n);total+=len(f)
        part={"name":n,"shape":"mesh","material":mat,"vertices":v,"faces":f};spec["parts"].append(part)
        spec["edit_session"]["parts"][n]={"state":s,"base_sha256":fingerprint(s),"operations":[]}
        receipt[n]={"route":route,"quads":len(f),"state_sha256":fingerprint(s),"max_plane_residual_m":res,**diagnostics}
    require(receipt and total<=cfg["max_quads"],"empty candidate or total quad budget")
    return spec,{"format":FORMAT,"input_sha256":fingerprint(cfg),"parts":receipt,"held_parts":[n for n,p in decision["parts"].items() if p["status"]=="hold"],"limits":"Partial candidate only; geometry validity does not establish art, dynamic clearance or inferred shapes."}
def main():
    p=argparse.ArgumentParser();p.add_argument("config",type=Path);p.add_argument("output",type=Path);a=p.parse_args()
    cfg=json.loads(a.config.read_text());decision=plan(cfg);spec,receipt=compile_design(cfg,decision)
    write(a.output,spec);write(a.output.with_suffix(".plan.json"),decision);write(a.output.with_suffix(".receipt.json"),receipt)
if __name__=="__main__":main()
