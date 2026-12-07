"""R07 independent armor-first design. No lofted exterior, no reused R06 mesh.
Reference outline/white polygons reused only as independent observations. Actual
individual plates are manually specified planar polygons, with physical thickness.
"""
import sys,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from shapely import constrained_delaunay_triangles
from shapely.geometry import Polygon
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"semantic_wireframe"))
from semantic_wireframe import intake,read,write,sha
S=.0035
# Independent manual outline from the original setting drawing (same R07/R05 mask coordinates).
OUTLINES={
"front":[(44,149),(51,147),(83,147),(91,150),(95,159),(97,174),(94,185),(89,198),(86,207),(80,215),(77,239),(49,239),(47,215),(40,204),(35,191),(32,175),(34,164),(39,154)],
"right":[(408,148),(427,145),(438,149),(449,158),(457,174),(454,185),(444,205),(434,213),(425,217),(423,239),(397,239),(395,216),(386,191),(384,183),(391,169),(398,155)],
"back":[(670,148),(711,148),(717,158),(724,175),(721,185),(715,202),(710,213),(707,218),(706,239),(670,239),(671,217),(666,211),(658,194),(653,174),(657,164)]}
BOXES={"front":(20,141,109,245),"right":(375,141,466,245),"back":(644,141,734,245)}
ORIG={"front":64,"right":420,"back":687}
WHITE={
"front":[(44,149),(47,148),(52,163),(56,182),(70,183),(77,167),(85,153),(91,150),(97,174),(94,185),(80,200),(76,215),(77,239),(71,239),(70,235),(60,235),(59,239),(49,239),(49,215),(48,199),(35,184),(32,175),(34,164),(39,154)],
"right":[(408,148),(430,164),(435,168),(435,194),(426,202),(419,216),(416,239),(397,239),(395,216),(386,191),(384,183),(390,181),(398,160)],
"back":[(670,148),(679,148),(679,166),(699,167),(704,148),(711,148),(717,158),(724,175),(721,185),(715,202),(710,213),(707,218),(700,218),(701,190),(697,187),(678,187),(675,191),(674,217),(668,216),(658,194),(653,174),(657,164)]}
REAR=[(427,145),(438,149),(449,158),(457,174),(453,183),(435,168),(427,162)]
YELLOW=[(410,192),(434,170),(434,176),(410,200)]
MATS={"ivory":{"rgb":[.83,.83,.81],"metallic":.12,"roughness":.48},"graphite":{"rgb":[.08,.09,.11],"metallic":.22,"roughness":.52},"amber":{"rgb":[.96,.58,.035],"metallic":.12,"roughness":.45}}

def xyz(x,y,r):return np.array([(x-64)*S,(y-420)*S,(242-r)*S],float)
def unit(n):return n/np.linalg.norm(n)
def main(out):
    out.mkdir(parents=True,exist_ok=False)
    views={}
    for name,poly in OUTLINES.items():
        x0,y0,x1,y1=BOXES[name];size=(x1-x0,y1-y0)
        local=lambda pts:[(x-x0,y-y0) for x,y in pts]
        mask=Image.new("L",size,0);ImageDraw.Draw(mask).polygon(local(poly),fill=255);mask.save(out/(name+"_mask.png"))
        im=Image.new("RGB",size,(15,20,25));d=ImageDraw.Draw(im)
        d.polygon(local(poly),fill=(41,44,49));d.polygon(local(WHITE[name]),fill=(215,215,208))
        if name=="right":d.polygon(local(REAR),fill=(215,215,208));d.polygon(local(YELLOW),fill=(244,164,12))
        im.save(out/(name+".png"))
        views[name]={"image":name+".png","mask":name+"_mask.png","origin_px":[ORIG[name]-x0,242-y0],"px_per_m":1/S,"role":"diagnostic" if name=="back" else "protected","min_iou":.99}
    write(out/"intake.json",{"asset_id":"LB01R-shin","revision":"SFM-R08","views":views,"materials":MATS})
    intake(out/"intake.json",out/"swm_intake.json");swm=read(out/"swm_intake.json")
    swm["points"]={};swm["edges"]={};swm["patches"]=[];faces={};regions={};plans={}
    def panel(name,uv,embed,outward,inward,material,role,region=None,accent=None):
        # Single physical primary plane. Concave outlines triangulated in their own
        # plane only for quad subdivision; they do not create additional ridges.
        pg=Polygon(uv)
        assert pg.is_valid and pg.area>1,(name,"invalid outline")
        n=unit(np.cross(embed(*uv[1])-embed(*uv[0]),embed(*uv[2])-embed(*uv[0])))
        if n@np.array(outward)<0:n=-n
        delta=np.array(inward)*S
        assert -n@delta>.0003,(name,"nonpositive normal thickness")
        points={};verts=[];loops=[];mats=[]
        def idx(q):
            key=tuple(round(float(x),8) for x in q)
            if key not in points:points[key]=len(verts);verts.append(embed(*key))
            return points[key]
        # Accent is material on the same principal plane, not a separate floating volume.
        pieces=[(pg,material)]
        if accent is not None:
            a=pg.intersection(Polygon(accent))
            if a.area>0:
                pieces=[(pg.difference(a),material),(a,"amber")]
        def polys(g):
            if g.is_empty:return []
            if g.geom_type=="Polygon":return [g]
            return [x for q in g.geoms for x in polys(q)]
        for geom,mat in pieces:
            for p in polys(geom):
                for t in constrained_delaunay_triangles(p).geoms:
                    q=[idx(q) for q in t.exterior.coords[:-1]]
                    if len(set(q))!=3:raise ValueError("degenerate region "+name)
                    if np.cross(verts[q[1]]-verts[q[0]],verts[q[2]]-verts[q[0]])@n<0:q=q[::-1]
                    loops.append(q);mats.append(mat)
        ids=[name+".p"+str(i) for i in range(len(verts))]
        for pid,v in zip(ids,verts):
            swm["points"][pid]={"fixed":dict(zip("xyz",map(float,v))),"fixed_reason":"Manual panel-plane design; inferred depth"}
        patch={"id":name,"part":name,"state":"confirmed","reason":"Independent physical armor or frame plate","material":material,"evidence":["front","right","back"],"mode":"shell","faces":[],"authored_support_edges":[],"inner_xyz":{pid:(v+delta).tolist() for pid,v in zip(ids,verts)},"thickness_reason":"Explicit plate thickness with closed end walls","min_thickness_m":.0003}
        edges=set();plane_d=float(n@verts[0])
        for i,(loop,mat) in enumerate(zip(loops,mats)):
            ps=[ids[j] for j in loop];r="r"+str(i)
            patch["faces"].append({"id":r,"vertices":ps,"state":"confirmed","reason":"Planar subdivisions of a single authored plate"})
            fid=name+"."+mat
            if fid not in faces:
                faces[fid]={"state":"confirmed","reason":"Manual panel identity","part":name,"role":role,"surface":"plane","material":mat,"origin":"mixed","patch_faces":[],"normal":n.tolist(),"offset_m":plane_d,"plane_reason":"One plane per independently specified plate","regions":[]}
            faces[fid]["patch_faces"].append(name+"/"+r)
            edges.update(tuple(sorted((a,b))) for a,b in zip(ps,ps[1:]+ps[:1]))
        patch["authored_support_edges"]=[list(e) for e in sorted(edges)]
        swm["patches"].append(patch)
        plans[name]={"polygon":uv,"normal":n.tolist(),"offset_m":plane_d,"thickness_vector_m":delta.tolist(),"normal_thickness_m":float(-n@delta),"material":material,"role":role}
        if region:
            view,poly=region;x0,y0,*_=BOXES[view]
            rid=name+".region"
            # Only manually identified interior regions (not model-derived full masks).
            regions[rid]={"view":view,"polygon":[[u-x0,v-y0] for u,v in poly],"state":"confirmed","kind":"physical","reason":"Manually traced visible primary panel interior; partial coverage"}
            # SFM compares all visible pixels of the face against this observed polygon;
            # leave partial observations as diagnostic trace, not false full-mask evidence.
            plans[name]["partial_observation"]=regions.pop(rid)
    F=lambda r:386+.24*(r-183)
    # Central main plate, V-cut upper edge and lower socket notch. No transverse divisions.
    panel("FrontY",[(55,183),(70,184),(78,199),(74,215),(73,238),(69,238),(69,235),(59,235),(59,238),(49,238),(50,215),(49,199)],lambda x,r:xyz(x,F(r),r),(0,-1,0),(0,2.6,0),"ivory","primary",("front",[(55,185),(70,186),(75,199),(71,231),(52,231),(52,200)]))
    # Two planar returns meet the central main plane along authored sloping seams.
    panel("FrontWingL",[(44,149),(48,149),(55,183),(49,199),(40,188),(32.5,175),(35,163),(39,154)],lambda x,r:xyz(x,F(r)+1.08*(55-.375*(r-183)-x),r),(-1,-1,0),(0,2.4,0),"ivory","bevel")
    panel("FrontWingR",[(85,151),(91,151),(95,161),(96.5,174),(94,185),(88,195),(78,199),(70,184)],lambda x,r:xyz(x,F(r)+1.08*(x-70-(8/15)*(r-184)),r),(1,-1,0),(0,2.4,0),"ivory","bevel")
    # Main side shield. The yellow marking is cut in the same logical plane.
    side=[(408,149),(435,168),(435,193),(416,214),(406,213),(395,216),(386,191),(384,183),(392,176),(398,160)]
    sideX=lambda y,r:93+.42*(y-435)-.15*(r-175)
    for side_name,sgn in (("R",1),("L",-1)):
        panel("SideShield"+side_name,side,lambda y,r,s=sgn:xyz(64+s*(sideX(y,r)-64),y,r),(sgn,0,0),(-sgn*2.6,0,0),"ivory","primary",accent=[(410,192),(433,171),(433,176),(410,198)])
        # Lower narrow side return below the main shield, no extra ring lines.
        panel("LowerReturn"+side_name,[(395,216),(406,213),(415,218),(415,238.5),(397,238.5)],lambda y,r,s=sgn:xyz(64+s*(73.6-.06*(r-215)-64),y,r),(sgn,0,0),(-sgn*2.1,0,0),"ivory","return")
        panel("RearCap"+side_name,[(427,145.5),(438,149),(449,158),(456.5,174),(453,183),(435,168),(427,162)],lambda y,r,s=sgn:xyz(64+s*(89+.16*(y-430)-.1*(r-175)-64),y,r),(sgn,0,0),(-sgn*2.4,0,0),"ivory","return")
        # Black structural side plate visible between the separate white shields.
        panel("SideFrame"+side_name,[(432,150),(447,158),(456,174),(453,185),(443,203),(431,215),(424,218),(422,238),(417,238),(418,216),(432,198),(439,175)],lambda y,r,s=sgn:xyz(64+s*(86+.11*(y-430)-.18*(r-175)-64),y,r),(sgn,0,0),(-sgn*6,0,0),"graphite","frame")
    # Back horseshoe split into upper bridge and two long, independently thickened cheeks.
    back=lambda u:751-u
    Ytop=lambda r:454+.69*(r-175)
    Ylow=lambda r:454-.44*(r-175)
    panel("RearUpperBridge",[(670,149),(678,149),(679,167),(700,167),(704,149),(711,149),(717,160),(723,175),(653.5,175),(657,164)],lambda u,r:xyz(back(u),Ytop(r),r),(0,1,0),(0,-2.8,0),"ivory","primary")
    panel("RearCrossbar",[(653.5,175),(723,175),(720,185),(701,190),(697,187),(678,187),(674,191),(659,187)],lambda u,r:xyz(back(u),Ylow(r),r),(0,1,0),(0,-2.8,0),"ivory","primary")
    panel("RearCheekL",[(659,187),(674,191),(674,216),(668,216),(662,207),(658,195)],lambda u,r:xyz(back(u),Ylow(r),r),(0,1,0),(0,-2.6,0),"ivory","return")
    panel("RearCheekR",[(701,190),(720,185),(714,202),(708,215),(700,217)],lambda u,r:xyz(back(u),Ylow(r),r),(0,1,0),(0,-2.6,0),"ivory","return")
    # Actual internal support separate from the armor. Single tapered planar front
    # profile thickened backward; top/bottom/edge walls close the core.
    panel("CentralFrame",[(53,147),(75,147),(77,169),(74,183),(72,202),(70,239),(54,239),(52,205),(54,183),(51,165)],lambda x,r:xyz(x,409+.03*(r-147),r),(0,-1,0),(0,11,0),"graphite","frame")
    # Rear open-window visible black spine. It is not a white-painted shell.
    panel("RearSpine",[(678,148),(700,148),(700,167),(699,185),(698,214),(698,239),(675,239),(675,214),(677,185)],lambda u,r:xyz(back(u),432-.13*(r-175),r),(0,1,0),(0,-4,0),"graphite","frame")
    # Each logical armor is a connected folded sheet, not an assembly of disconnected
    # plane objects. Shared seam endpoints are welded and inner positions solved
    # against all incident principal planes. Subdivision remains inside each plane.
    def fold(name,parts):
        selected=[p for p in swm["patches"] if p["id"] in parts]
        assert len(selected)==len(parts)
        old_to_new={};xyzs=[];index={};oldfaces={};loops=[];edges=set();inc={}
        for p in selected:
            for pid in p["inner_xyz"]:
                v=np.array([swm["points"][pid]["fixed"][a] for a in "xyz"])
                key=tuple(np.round(v,9))
                if key not in index:index[key]=len(xyzs);xyzs.append(v)
                old_to_new[pid]=name+".p"+str(index[key])
            for row in p["faces"]:
                oldfaces[p["id"]+"/"+row["id"]]=name+"/r"+str(len(loops))
                q=[old_to_new[k] for k in row["vertices"]]
                loops.append({"id":"r"+str(len(loops)),"vertices":q,"state":"confirmed","reason":"Connected folded armor plane"})
                edges.update(tuple(sorted((a,b))) for a,b in zip(q,q[1:]+q[:1]))
        byrow={name+"/"+r["id"]:r for r in loops}
        for fid,f in faces.items():
            if f["part"] not in parts:continue
            f["part"]=name;f["patch_faces"]=[oldfaces[k] for k in f["patch_faces"]]
            for k in f["patch_faces"]:
                for p in byrow[k]["vertices"]:inc.setdefault(p,[]).append(f["normal"])
        for p in old_to_new:del swm["points"][p]
        inner={}
        for i,v in enumerate(xyzs):
            pid=name+".p"+str(i);ns=np.unique(np.round(inc[pid],10),axis=0)
            d=np.linalg.lstsq(ns,np.full(len(ns),-.007),rcond=1e-10)[0]
            assert np.max(np.abs(ns@d+.007))<1e-7 and np.linalg.norm(d)<.026,(name,"incompatible fold thickness")
            swm["points"][pid]={"fixed":dict(zip("xyz",map(float,v))),"fixed_reason":"Shared fold intersection of authored panel planes"}
            inner[pid]=(v+d).tolist()
        swm["patches"]=[p for p in swm["patches"] if p["id"] not in parts]+[{"id":name,"part":name,"state":"confirmed","reason":"One physical connected folded armor","material":"ivory","evidence":["front","right","back"],"mode":"shell","faces":loops,"authored_support_edges":[list(e) for e in sorted(edges)],"inner_xyz":inner,"thickness_reason":"Inner vertex solved on incident inward offset planes","min_thickness_m":.0069}]
        plans[name]={"folded_from":parts,"thickness_normal_m":.007,"shared_vertices":len(xyzs),"principle":"Single welded armor, distinct logical planes retained"}
    fold("FrontArmor",["FrontY","FrontWingL","FrontWingR"])
    fold("RearArmor",["RearUpperBridge","RearCrossbar","RearCheekL","RearCheekR"])
    swm["review_resolution"]=768
    write(out/"swm.json",swm)
    write(out/"regions.json",{"format":"SERA_SFM_REGIONS_V1","swm_sha256":sha(out/"swm.json"),"regions":regions})
    write(out/"sfm.json",{"format":"SERA_SFM_V1","swm":{"path":"swm.json","sha256":sha(out/"swm.json")},"regions":{"path":"regions.json","sha256":sha(out/"regions.json")},"faces":faces})
    write(out/"panel_design.json",{"parts":plans,"no_exterior_loft":True,"notes":"Physical folded front and rear armor, separate side shields and rear caps, shared fold vertices, separate core structure. Reference polygons reused for same-condition outline review. Partial observed regions not scored as full faces. Diagnostic only."})
if __name__=="__main__":main(Path(sys.argv[1]))
