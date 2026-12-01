"""Design-first folded armor shells. Coordinates in meters, Z is thickness axis.

Each longitudinal band has a fixed transverse slope. Moving rail positions
and ridge heights between sections changes the footprint without warping
the quadrilateral faces. This is a 2.5D folded sheet, not a general CAD solid.
"""
from copy import deepcopy
import math
import json
from quad_authoring import require, xyz, sub, cross, dot
from mesh_edit_session import initialize, fingerprint
from constrained_edit import measure

def number(x,lo,hi,label):
    require(type(x) in (int,float) and math.isfinite(x) and lo<=x<=hi,"invalid "+label)
    return float(x)

def bounds(points):
    return [[min(p[i] for p in points),max(p[i] for p in points)] for i in range(3)]

def gap(a,b):
    # Conservative distance between bounding boxes; overlapping boxes are not
    # accepted as evidence of clearance even if real surfaces might be disjoint.
    return max(max(x[0]-y[1],y[0]-x[1],0) for x,y in zip(a,b))

def sheet(cfg):
    rails=cfg["rails"]; sections=cfg["sections"]
    require(isinstance(rails,list) and 2<=len(rails)<=16 and len(set(rails))==len(rails),"unique rails required")
    require(all(isinstance(r,str) and r.strip() for r in rails),"invalid rail name")
    require(isinstance(sections,list) and 2<=len(sections)<=32,"section count")
    n=len(rails); m=len(sections)
    anchor=rails.index(cfg["ridge"])
    slopes=[math.tan(math.radians(number(a,-75,75,"fold angle"))) for a in cfg["band_angles_deg"]]
    require(len(slopes)==n-1,"one angle per band")
    thickness=number(cfg["thickness_m"],.0002,.1,"Z thickness")
    min_normal=number(cfg.get("min_normal_thickness_m",.0002),.0001,.1,"minimum perpendicular thickness")
    grid=[]; last_y=None
    for row in sections:
        y=number(row["y"],-10,10,"section y")
        require(last_y is None or y-last_y>=.0005,"sections must be ordered")
        last_y=y
        xs=[number(x,-10,10,"rail x") for x in row["x"]]
        require(len(xs)==n and all(b-a>=.0005 for a,b in zip(xs,xs[1:])),"ordered rails required")
        z=[0.0]*n
        z[anchor]=number(row["ridge_z"],-10,10,"ridge height")
        for k in range(anchor,n-1): z[k+1]=z[k]+slopes[k]*(xs[k+1]-xs[k])
        for k in range(anchor-1,-1,-1): z[k]=z[k+1]-slopes[k]*(xs[k+1]-xs[k])
        grid.extend([[x,y,h] for x,h in zip(xs,z)])
    omitted=set()
    for cell in cfg.get("open_cells",[]):
        require(isinstance(cell,list) and len(cell)==2 and all(type(i) is int for i in cell),"invalid opening cell")
        r,k=cell
        require(0<=r<m-1 and 0<=k<n-1,"opening outside sheet")
        omitted.add((r,k))
    cells={(r,k) for r in range(m-1) for k in range(n-1)}-omitted
    require(cells,"empty sheet")
    todo=[min(cells)]; visited=set()
    while todo:
        r,k=todo.pop()
        if (r,k) in visited: continue
        visited.add((r,k))
        todo.extend(x for x in ((r-1,k),(r+1,k),(r,k-1),(r,k+1)) if x in cells and x not in visited)
    require(visited==cells,"disconnected sheet: use distinct armor parts")
    raw=[]; names=[]
    for r,k in sorted(cells):
        a=r*n+k
        raw.append([a,a+1,a+n+1,a+n])
        names.append({"section":r,"band":[rails[k],rails[k+1]]})
    used=sorted({i for f in raw for i in f}); index={i:j for j,i in enumerate(used)}
    outer=[grid[i] for i in used]
    faces=[[index[i] for i in f] for f in raw]
    N=len(outer)
    ed={}
    min_wall=float("inf")
    for f in faces:
        a,b,c,d=[outer[i] for i in f]
        normal=cross(sub(c,a),sub(d,b)); norm=math.hypot(*normal)
        require(norm>1e-12 and normal[2]>0,"invalid sheet normal")
        min_wall=min(min_wall,thickness*normal[2]/norm)
        for i,j in zip(f,f[1:]+f[:1]): ed.setdefault(tuple(sorted((i,j))),[]).append((i,j))
    require(min_wall>=min_normal,"perpendicular thickness below minimum")
    border=[e[0] for e in ed.values() if len(e)==1]
    degree={}
    for a,b in border:
        degree[a]=degree.get(a,0)+1; degree[b]=degree.get(b,0)+1
    require(all(d==2 for d in degree.values()),"pinched boundary/opening")
    verts=outer+[[x,y,z-thickness] for x,y,z in outer]
    fs=faces+[[i+N for i in reversed(f)] for f in faces]+[[b,a,a+N,b+N] for a,b in border]
    state=initialize({"vertices":verts,"faces":fs})
    measurements=measure(state)
    max_res=max(r["residual_m"] for r in measurements.values())
    require(max_res<=1e-8 and all(r["min_signed_corner_m2"]>0 for r in measurements.values()),"nonplanar or folded quad")
    ridge_ids=["V"+str(index[r*n+anchor]) for r in range(m) if r*n+anchor in index]
    rail_ids={name:["V"+str(index[r*n+k]) for r in range(m) if r*n+k in index] for k,name in enumerate(rails)}
    report={"ridge_vertices":ridge_ids,"rails":rail_ids,"outer_faces":names,"outer_count":len(faces),
            "rim_face_ids":["F"+str(i) for i in range(len(faces)*2,len(fs))],
            "opening_cells":sorted(omitted),"thickness_axis":"Z","thickness_m":thickness,
            "min_face_perpendicular_thickness_m":min_wall,"min_required_perpendicular_m":min_normal,
            "pairs":[["V"+str(i),"V"+str(i+N)] for i in range(N)],
            "bounds_m":bounds(verts),"max_plane_residual_m":max_res,"state_sha256":fingerprint(state),
            "vertices":len(verts),"quads":len(fs)}
    return verts,fs,report

# Geometry families, not decorative overlays. Each uses explicit cross-section
# rails and angular bands; users may override the entire sheet definition.
GRAMMARS=("wedge","faceted","split","vented","layered","ribbed")
def grammar(kind,p):
    require(kind in GRAMMARS,"unknown grammar")
    w=number(p["width_m"],.025,.5,"width")
    l=number(p["length_m"],.04,.8,"length")
    h=number(p["ridge_height_m"],.005,.2,"ridge height")
    t=number(p["thickness_m"],.0005,.02,"thickness")
    clearance=number(p.get("clearance_m",.002),.0005,.02,"clearance")
    material=p.get("material","neutral")
    def panel(name,rails,angles,ys,profiles,zs,opens=None):
        return {"name":name,"material":material,"rails":rails,"ridge":rails[len(rails)//2],
                "band_angles_deg":angles,"thickness_m":t,"min_normal_thickness_m":t*.25,
                "sections":[{"y":y*l,"x":[x*w for x in row],"ridge_z":z} for y,row,z in zip(ys,profiles,zs)],
                "open_cells":opens or []}
    # Opt-in R2: each armor function has its own primary outline and fold
    # hierarchy. The historical shared-taper study remains reproducible.
    profile_id=p.get("shape_profile","legacy")
    require(profile_id in ("legacy","forearm_r2"),"unknown shape profile")
    if profile_id=="forearm_r2":
        def rows(fractions,scales,offsets=None):
            shifts=offsets or [0]*len(scales)
            return [[a*s+c for a in fractions] for s,c in zip(scales,shifts)]
        if kind=="wedge":
            # Broad elbow shoulder, long narrowing wrist, offset load ridge.
            return [panel("DorsalShell",["left_edge","shoulder_fold","main_ridge","right_edge"],
                          [48,6,-25],[-.5,-.39,-.12,.31,.5],
                          rows([-.5,-.34,-.08,.5],[.82,1,.96,.66,.43],[0,0,.015,.035,.045]),
                          [h*.76,h,h*.98,h*.70,h*.51])]
        if kind=="faceted":
            # Wide primary face framed by two narrow, steep shoulder facets.
            return [panel("DorsalShell",["left_edge","left_chamfer","main_ridge","right_chamfer","right_edge"],
                          [57,5,-5,-57],[-.5,-.40,-.22,.27,.42,.5],
                          rows([-.5,-.38,0,.38,.5],[.58,.88,1,.94,.78,.58]),
                          [h*.64,h*.89,h,h*.92,h*.77,h*.62])]
        if kind=="split":
            # Independent rails with a longitudinal opening that widens toward wrist.
            g=clearance/(2*w)
            require(g<.08,"split gap too wide for R2")
            ys=[-.5,-.38,-.10,.30,.5]
            outer=[.35,.49,.50,.43,.30]
            inner=[g,g,g*1.5,g*2.0,g*2.5]
            z=[h*.62,h*.95,h,h*.85,h*.65]
            return [panel("LeftShell",["left_edge","left_ridge","inner_edge"],[45,-7],ys,
                          [[-a,-a*.62,-b] for a,b in zip(outer,inner)],z),
                    panel("RightShell",["inner_edge","right_ridge","right_edge"],[7,-45],ys,
                          [[b,a*.62,a] for a,b in zip(outer,inner)],z)]
        if kind=="vented":
            # Two separated real through-openings in a recessed central band.
            ys=[-.5,-.39,-.27,-.08,.04,.24,.37,.5]
            return [panel("DorsalShell",["left_edge","left_fold","vent_left","vent_right","right_fold","right_edge"],
                          [49,-4,0,4,-49],ys,
                          rows([-.5,-.36,-.13,.13,.36,.5],[.67,.95,1,.94,.88,.80,.64,.52]),
                          [h*.69,h*.95,h,h*.93,h*.89,h*.82,h*.68,h*.54],[[2,2],[4,2]])]
        if kind=="layered":
            # Broad base and compact raised cap. Still a separated shell study;
            # mounting hardware is deliberately not implied.
            base=panel("BaseShell",["left_edge","main_ridge","right_edge"],[26,-26],
                       [-.5,-.35,.14,.40,.5],rows([-.5,0,.5],[.66,1,.94,.74,.55]),
                       [h*.67,h,h*.94,h*.72,h*.57])
            cap=panel("FloatingPlate",["left_edge","left_fold","main_ridge","right_fold","right_edge"],
                      [26,4,-4,-26],[-.32,-.22,.10,.24],
                      rows([-.29,-.19,0,.19,.29],[.72,1,.83,.52]),
                      [h+clearance+t+w*.13]*4)
            return [base,cap]
        # Narrow longitudinal spine, broad flat shoulders, short wrist relief.
        return [panel("DorsalShell",["left_edge","left_fold","rib_left","rib_peak","rib_right","right_fold","right_edge"],
                      [48,2,55,-55,-2,-48],[-.5,-.42,-.15,.20,.36,.5],
                      rows([-.5,-.38,-.075,0,.075,.38,.5],[.65,.90,1,.92,.76,.45]),
                      [h*.58,h*.87,h,h*.98,h*.72,h*.51])]
    y=[-.5,-.32,.32,.5]
    taper=[.60,1,.92,.70]
    z=[h*.7,h,h*.92,h*.60]
    def profile(fractions,scales=taper):
        return [[a*s for a in fractions] for s in scales]
    if kind=="wedge":
        return [panel("DorsalShell",["left_edge","main_ridge","right_edge"],[27,-20],y,profile([-.5,-.06,.5]),z)]
    if kind=="faceted":
        return [panel("DorsalShell",["left_edge","left_fold","main_ridge","right_fold","right_edge"],[55,8,-8,-55],y,profile([-.5,-.34,0,.34,.5]),z)]
    if kind=="split":
        g=clearance/(2*w)
        require(g<.12,"split gap too wide")
        return [panel("LeftShell",["left_edge","left_ridge","inner_edge"],[35,-9],y,[[-.5*s,-.27*s,-g] for s in taper],z),
                panel("RightShell",["inner_edge","right_ridge","right_edge"],[9,-35],y,[[g,.27*s,.5*s] for s in taper],z)]
    if kind=="vented":
        return [panel("DorsalShell",["left_edge","left_fold","vent_left","vent_right","right_fold","right_edge"],[48,8,0,-8,-48],
                      [-.5,-.34,-.18,.18,.34,.5],profile([-.5,-.34,-.11,.11,.34,.5],[.65,1,1,1,.88,.65]),[h*.68,h,h,h,h*.86,h*.6],[[2,2]])]
    if kind=="layered":
        base=panel("BaseShell",["left_edge","main_ridge","right_edge"],[22,-22],y,profile([-.5,0,.5]),z)
        # Upper shell clears the entire lower AABB in Z. Floating concept, no
        # mounting mechanism implied.
        upper=panel("FloatingPlate",["left_edge","main_ridge","right_edge"],[12,-12],[-.32,-.15,.20,.34],
                    profile([-.32,0,.32],[.7,1,1,.72]),[h+clearance+t+w*.10]*4)
        return [base,upper]
    return [panel("DorsalShell",["left_edge","left_fold","rib_left","rib_peak","rib_right","right_fold","right_edge"],
                  [42,3,56,-56,-3,-42],y,profile([-.5,-.34,-.08,0,.08,.34,.5]),z)]

def compile_shells(spec,out):
    cfg=spec.get("design_shell")
    if cfg is None: return spec,None
    if cfg.get("format")=="SERA_ARMOR_BODY_V42":
        from armor_body import compile_body
        return compile_body(spec,out)
    require(cfg.get("format")=="SERA_DESIGN_SHELL_V4","invalid design shell format")
    require(spec.get("quad_authoring",{}).get("stage")=="silhouette","initial design studies only")
    require(not spec.get("parts") and not spec.get("edit_session"),"standalone shell design required")
    require(not any(k in spec for k in ("mechanism_graph","hard_surface","surface_authoring")),"no mixed compiler input")
    require(isinstance(cfg.get("purpose"),str) and cfg["purpose"].strip(),"functional purpose required")
    require(("grammar" in cfg)!=("sheets" in cfg),"choose grammar or explicit sheets")
    sheets=grammar(cfg["grammar"],cfg["parameters"]) if "grammar" in cfg else cfg["sheets"]
    require(isinstance(sheets,list) and 1<=len(sheets)<=8,"sheet count")
    env=cfg["envelope_m"]
    require(len(env)==3 and all(len(r)==2 and all(type(x) in (int,float) and math.isfinite(x) for x in r) and r[0]<r[1] for r in env),"invalid envelope")
    clearance=number(cfg.get("min_clearance_m",.001),.0001,.1,"clearance")
    parts=[]; report={}; ids={}
    for s in sheets:
        name=s["name"]
        require(isinstance(name,str) and name.strip() and name not in report,"duplicate sheet")
        v,f,r=sheet(s)
        require(all(a[0]>=b[0]-1e-9 and a[1]<=b[1]+1e-9 for a,b in zip(r["bounds_m"],env)),"shell outside envelope: "+name)
        require(s["material"] in spec["materials"],"unknown material")
        parts.append({"shape":"mesh","name":name,"material":s["material"],"vertices":v,"faces":f})
        report[name]=r;ids[name]={"operations":[]}
    names=list(report)
    for i,a in enumerate(names):
        for b in names[i+1:]:
            require(gap(report[a]["bounds_m"],report[b]["bounds_m"])>=clearance,"shell clearance cannot be certified")
    packet={"format":"SERA_DESIGN_SHELL_REPORT_V4","purpose":cfg["purpose"],"grammar":cfg.get("grammar","explicit"),
            "envelope_m":env,"min_clearance_m":clearance,"parts":report,"source_sha256":fingerprint(cfg),
            "limits":"Z-offset thickness, conservative AABB clearance, no attachment or aesthetic approval."}
    (out/"design_shell_source.json").write_text(json.dumps(cfg,indent=2),encoding="utf-8")
    (out/"design_shell_report.json").write_text(json.dumps(packet,indent=2),encoding="utf-8")
    result=deepcopy(spec);result.pop("design_shell")
    result["parts"]=parts
    result["edit_session"]={"format":"SERA_MESH_EDIT_V2","parts":ids}
    return result,packet

def verify_actual(objects,edit_report,packet,out):
    if packet.get("format")=="SERA_ARMOR_BODY_REPORT_V42":
        from armor_body import verify_body
        return verify_body(objects,edit_report,packet,out)
    nodes={o.name:o for o in objects};rows={};limits=packet["envelope_m"]
    for name,plan in packet["parts"].items():
        obj=nodes[name];meta=edit_report[name];v={meta["vertices"][p.index]:list(p.co) for p in obj.data.vertices}
        bb=bounds(list(v.values()))
        max_res=max(p["plane_residual_m"] for p in meta["face_metrics"])
        pair_error=max(math.dist(sub(v[a],v[b]),[0,0,plan["thickness_m"]]) for a,b in plan["pairs"])
        # Use ID rather than polygon order for actual outer-face normal check.
        outer_ids={"F"+str(i) for i in range(plan["outer_count"])}
        min_wall=min(plan["thickness_m"]*p["normal_local"][2] for p in meta["face_metrics"] if p["id"] in outer_ids)
        passed=meta["state_sha256"]==plan["state_sha256"] and max_res<=1e-5 and pair_error<=1e-6 and min_wall>=plan["min_required_perpendicular_m"]-1e-6 and all(a[0]>=b[0]-1e-6 and a[1]<=b[1]+1e-6 for a,b in zip(bb,limits))
        rows[name]={"passed":passed,"bounds_m":bb,"max_plane_residual_m":max_res,"max_thickness_pair_error_m":pair_error,"min_face_perpendicular_thickness_m":min_wall}
    pairs=[]
    for i,a in enumerate(rows):
        for b in list(rows)[i+1:]:
            g=gap(rows[a]["bounds_m"],rows[b]["bounds_m"])
            pairs.append({"parts":[a,b],"axis_clearance_m":g,"passed":g>=packet["min_clearance_m"]-1e-6})
    passed=all(r["passed"] for r in rows.values()) and all(p["passed"] for p in pairs)
    (out/"design_shell_actual.json").write_text(json.dumps({"passed":passed,"parts":rows,"clearance":pairs,"visual_review":"pending"},indent=2),encoding="utf-8")
    require(passed,"actual shell gate failed")
