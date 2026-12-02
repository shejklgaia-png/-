"""V4.6 bounded mechanism-first authoring.
Frame preview first; armor candidate only after accepted frame stage and verified source.
Analytical common-frame bounds, conservative joint envelopes. No dynamic simulation.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,quad_loft,digest
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from armor_body import shell,bounds,box
from production_gate import base
from shape_hierarchy_review import assess

FORMAT="SERA_MECHANISM_FIRST_V46"
EPS=1e-8
def overlap(a,b):
    return all(min(x[1],y[1])-max(x[0],y[0])>EPS for x,y in zip(a,b))
def inside(a,b):
    return all(x[0]>=y[0]-EPS and x[1]<=y[1]+EPS for x,y in zip(a,b))
def annulus(axis,center,outer,inner,depth,sides):
    require(axis in ("X","Y") and 8<=sides<=24 and sides%2==0 and 0<inner<outer and depth>0,"annulus parameters")
    v=[]
    # +X basis (Y,Z); +Y basis (Z,X). Circular facets use the same angle on both radii.
    for t,r in ((-depth/2,outer),(depth/2,outer),(depth/2,inner),(-depth/2,inner)):
        for i in range(sides):
            ang=2*math.pi*i/sides;u=r*math.cos(ang);w=r*math.sin(ang)
            p=(t,u,w) if axis=="X" else (w,t,u)
            v.append([a+b for a,b in zip(center,p)])
    f=[]
    for j in range(4):
        for i in range(sides):
            a=j*sides+i;b=j*sides+(i+1)%sides
            c=((j+1)%4)*sides+(i+1)%sides;d=((j+1)%4)*sides+i
            f.append([a,b,c,d])
    # Outer band winding above is outward; validate volume explicitly.
    return v,f

def prepare(cfg):
    require(cfg["format"]==FORMAT and cfg["basis"]=="proxy","explicit proxy-only basis required")
    env=cfg["envelope_m"];parts=[];records={}
    def add(n,mat,v,f,role,why):
        require(n not in records and mat in cfg["materials"] and why,"node metadata")
        state=initialize({"vertices":v,"faces":f});res=planar(state)
        require(volume(state)>0,"positive volume required "+n)
        bb=bounds(v);require(inside(bb,env),"envelope exceeded "+n)
        parts.append({"name":n,"shape":"mesh","material":mat,"vertices":v,"faces":f})
        records[n]={"role":role,"reason":why,"bounds_m":bb,"state_sha256":fingerprint(state),"quads":len(f),"plane_residual_m":res}
    keepouts=[]
    for n in cfg["nodes"]:
        name=n["name"];role=n["role"];kind=n["kind"]
        if kind=="annulus":
            v,f=annulus(n["axis"],n["center_m"],n["outer_radius_m"],n["inner_radius_m"],n["depth_m"],n["sides"])
            require(role in ("joint","bearing"),"annulus role")
            c=n["center_m"];r=n["outer_radius_m"]+n["joint_clearance_m"]
            require(.001<=n["joint_clearance_m"]<=.02,"joint clearance")
            # Conservative cylinder bounding box along joint axis; no swept attached limb guarantee.
            ax=0 if n["axis"]=="X" else 1
            b=[[x-r,x+r] if i!=ax else [x-n["depth_m"]/2-n["joint_clearance_m"],x+n["depth_m"]/2+n["joint_clearance_m"]] for i,x in enumerate(c)]
            keepouts.append({"joint":name,"axis":n["axis"],"center_m":c,"bounds_m":b,"range_deg":n["range_deg"],"limits":"static actuator envelope only; attached link sweep unverified"})
        elif kind=="loft":
            v,f=quad_loft(n["rings"])
        elif kind=="box":
            v,f=box(n["bounds_m"])
        else:raise ValueError("unsupported node kind")
        add(name,n["material"],v,f,role,n["reason"])
    contacts=[];allowed=set()
    for c in cfg["contacts"]:
        a,b=c["a"],c["b"];axis=c["axis"];aa=records[a]["bounds_m"];bb=records[b]["bounds_m"]
        require(a!=b and type(axis) is int and 0<=axis<=2,"invalid contact")
        require(abs(aa[axis][1]-bb[axis][0])<EPS or abs(bb[axis][1]-aa[axis][0])<EPS,"contact planes do not meet")
        require(all(min(aa[i][1],bb[i][1])-max(aa[i][0],bb[i][0])>=.001 for i in range(3) if i!=axis),"contact footprint missing")
        pair=frozenset((a,b));require(pair not in allowed,"duplicate contact")
        allowed.add(pair);contacts.append(c)
    for i,a in enumerate(records):
        for b in list(records)[i+1:]:
            require(not overlap(records[a]["bounds_m"],records[b]["bounds_m"]),"unapproved frame AABB overlap "+a+"/"+b)
    reached={cfg["root"]}
    require(reached<=records.keys(),"missing frame root")
    for _ in records:
        for c in contacts:
            if c["a"] in reached:reached.add(c["b"])
            if c["b"] in reached:reached.add(c["a"])
    require(reached==set(records),"disconnected mechanism")
    proposals=[]
    for a in cfg["armor_zones"]:
        # An authored zone and section Y stations are mandatory; widths/heights derive from
        # actual mechanism boxes intersecting the interval, not a hardcoded external shell.
        lo,hi=a["y_range_m"];clear=a["clearance_m"];wall=a["wall_m"]
        require(hi-lo>=.015 and .002<=clear<=.012 and .002<=wall<=.008,"zone dimensions")
        included=[n for n,b in records.items() if min(hi,b["bounds_m"][1][1])-max(lo,b["bounds_m"][1][0])>EPS]
        require(included and set(a["supports"])<=set(included),"zone support missing")
        # Derive one conservative envelope per authored longitudinal station interval.
        sections=[]
        for station in a["stations_m"]:
            require(lo-EPS<=station<=hi+EPS,"station outside zone")
            radius=a["station_window_m"];require(.005<=radius<=.08,"window")
            subset=[records[n]["bounds_m"] for n in included if records[n]["bounds_m"][1][0]<=station+radius and records[n]["bounds_m"][1][1]>=station-radius]
            require(subset,"no mechanism at station")
            l=min(b[0][0] for b in subset)-clear-wall;r=max(b[0][1] for b in subset)+clear+wall
            roof=max(b[2][1] for b in subset)+clear+wall;bottom=min(b[2][0] for b in subset)-clear
            # Fixed chamfer is small relative to conservative cavity margin.
            chamfer=min(clear*.5,.004)
            sections.append({"y":station,"left":l,"right":r,"roof":roof,"bottom":bottom,
                 "left_chamfer":chamfer,"right_chamfer":chamfer,"roof_wall":wall,"side_wall":wall})
        require(sections[0]["y"]==lo and sections[-1]["y"]==hi,"end stations must match zone")
        v,f,_=shell(sections)
        st=initialize({"vertices":v,"faces":f});planar(st);require(volume(st)>0,"invalid proposed armor")
        bb=bounds(v);require(inside(bb,env),"proposed armor outside envelope")
        for j in keepouts:require(not overlap(bb,j["bounds_m"]),"armor enters joint keepout "+j["joint"])
        # Conservative continuous interval check: section rails are affine between stations,
        # and both segment endpoints must enclose the clipped component box.
        for p,q in zip(sections,sections[1:]):
            for n in included:
                b=records[n]["bounds_m"]
                start=max(p["y"],b[1][0]);end=min(q["y"],b[1][1])
                if end-start<=EPS:continue
                for y in (start,end):
                    t=(y-p["y"])/(q["y"]-p["y"])
                    at=lambda k:p[k]+t*(q[k]-p[k])
                    require(at("left")+wall+chamfer<=b[0][0]-clear+chamfer+EPS and at("right")-wall-chamfer>=b[0][1]+clear-chamfer-EPS and at("roof")-wall>=b[2][1]+clear-EPS and at("bottom")<=b[2][0]-clear+EPS,"zone cavity fails "+n)
        proposals.append({"name":a["name"],"material":a["material"],"sections":sections,"bounds_m":bb,
          "mechanism_nodes":included,"support_targets":a["supports"],"clearance_m":clear,"quads":len(f),
          "state_sha256":fingerprint(st),"status":"proposal_only_support_geometry_and_visual_review_pending"})
    for i,a in enumerate(proposals):
        for b in proposals[i+1:]:require(not overlap(a["bounds_m"],b["bounds_m"]),"armor zones overlap")
    require(sum(r["quads"] for r in records.values())<=cfg["frame_quad_budget"],"frame budget")
    spec={"format":"SERA_MODELING_STUDIO_V1","name":cfg["name"],"materials":cfg["materials"],"parts":parts,
       "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":cfg["asset_id"],"stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
       "edit_session":{"format":"SERA_MESH_EDIT_V2","parts":{p["name"]:{"operations":[]} for p in parts}},
       "clay_review":True,"review_resolution":512,"review_cameras":cfg["review_cameras"]}
    report={"format":FORMAT,"basis":"proxy","asset_id":cfg["asset_id"],"source_sha256":fingerprint(cfg),
        "parts":records,"contacts":contacts,"joint_keepouts":keepouts,"armor_proposals":proposals,
        "limits":"Frame first. AABB contact footprint, analytic cavity and static joint envelopes only. Actual bearing contact, support hardware, attached-link sweep, real SERA fit, art approval and native viewer are not established."}
    return spec,report

def verify_frame(root,report):
    e,rows=base(root);require(e["asset_id"]==report["asset_id"],"asset mismatch")
    actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(report["parts"])=={r["part"] for r in rows},"frame part mismatch")
    for n,p in report["parts"].items():
        require(actual[n]["state_sha256"]==p["state_sha256"],"actual state mismatch "+n)
    return {"format":FORMAT,"source_verified":True,"model_sha256":e["files"]["model.glb"],"parts":len(rows),
            "original_quads":sum(r["faces"] for r in rows),"armor_proposals":len(report["armor_proposals"]),"armor_release":"blocked_pending_staged_frame_review_and_support_design"}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("config",type=Path);p.add_argument("design",type=Path)
    a=p.parse_args();spec,report=prepare(json.loads(a.config.read_text()))
    a.design.write_text(json.dumps(spec,ensure_ascii=False,indent=2)+"\n")
    a.design.with_suffix(".receipt.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
if __name__=="__main__":main()
