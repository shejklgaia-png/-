"""SWM V1: immutable image observations, semantic edges, calibrated reconstruction.
CPU only. No automatic approval, no image synthesis, no game runtime dependency."""
import argparse, hashlib, json, math, re, sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))

FORMAT="SERA_SWM_V1"
# Blender world metres, camera horizontal direction; image vertical is down.
AXES={"front":(0,1),"back":(0,-1),"right":(1,1),"left":(1,-1)}
KINDS={"unknown","silhouette","convex","concave","panel_seam","bevel","step","joint","opening","material","shading","occlusion"}
NON_GEOMETRIC={"unknown","silhouette","material","shading","occlusion"}
STATES={"candidate","confirmed","deferred"}
def require(ok,msg):
    if not ok: raise ValueError("SWM: "+msg)
def read(p): return json.loads(Path(p).read_text(encoding="utf-8"))
def write(p,x):
    with Path(p).open("x",encoding="utf-8") as f: json.dump(x,f,ensure_ascii=False,indent=2,allow_nan=False)
def sha(p):
    with Path(p).open("rb") as f: return hashlib.file_digest(f,"sha256").hexdigest()
def number(x):
    require(type(x) in (int,float) and math.isfinite(x),"finite numeric value required")
    return float(x)
def point(p,n):
    require(isinstance(p,(list,tuple)) and len(p)==n,"invalid coordinate")
    return tuple(number(v) for v in p)
def ident(s):
    require(isinstance(s,str) and re.fullmatch(r"[A-Za-z0-9_.-]{1,96}",s),"invalid identifier")
    return s
def local(root,path):
    p=(root/path).resolve()
    require(p.is_relative_to(root.resolve()) and p.is_file(),"missing/unsafe evidence path")
    return p
def source_file(root,entry):
    p=local(root,entry["path"])
    require(sha(p)==entry["sha256"],"source SHA mismatch: "+entry["path"])
    return p
def calibrate(view):
    origin=point(view["origin_px"],2);s=number(view["px_per_m"])
    require(s>0,"positive view scale required")
    return origin,s
def project(xyz,name,view):
    (ox,oy),s=calibrate(view);a,sign=AXES[name]
    return (ox+sign*s*xyz[a],oy-s*xyz[2])
def height(p,view):
    return (calibrate(view)[0][1]-p[1])/calibrate(view)[1]
def validate(doc,root):
    require(doc["format"]==FORMAT,"format")
    ident(doc["asset_id"]);ident(doc["revision"])
    require(doc["axes"]=="Blender_X_right_Y_back_Z_up","axis contract")
    views=doc["views"]
    require("front" in views and bool({"left","right"}&set(views)) and set(views)<=set(AXES),"front plus side required")
    from PIL import Image
    for name,v in views.items():
        calibrate(v)
        require(v.get("role") in ("protected","diagnostic"),"view role required")
        image=source_file(root,v["image"]);mask=source_file(root,v["mask"])
        with Image.open(image) as im, Image.open(mask) as mk:
            require(im.size==mk.size==tuple(v["size"]) and max(im.size)<=4096,"view size mismatch")
            require(set(mk.convert("L").getdata())<={0,255},"binary mask required")
        require(0<number(v.get("min_iou",.99))<=1,"IoU limit")
    require(views["front"]["role"]=="protected" and any(views[v]["role"]=="protected" for v in ("left","right") if v in views),"front/side must be protected")
    lines=doc["lines"]
    require(isinstance(lines,dict) and len(lines)<=50000,"line limit")
    for key,l in lines.items():
        ident(key);v=views[l["view"]];w,h=v["size"]
        require(l["kind"] in KINDS and l["state"] in STATES,"line kind/state")
        require(l.get("part") is None or ident(l["part"]),"part ID")
        pts=[point(p,2) for p in l["pixels"]]
        require(2<=len(pts)<=50000 and all(0<=x<w and 0<=y<h for x,y in pts),"line pixel bounds")
        if l["state"]=="confirmed":
            require(bool(l.get("reason")),"confirmed attribute needs reason")
        if l.get("locked"):
            require(l["kind"]=="silhouette" and l["state"]=="confirmed","locked silhouette cannot be relabelled")
    # The immutable observations are stored independently from editable labels.
    lock=source_file(root,doc["observation_lock"])
    original=read(lock)
    require(original["views"]==views,"calibration/evidence changed; create a new intake revision")
    require(set(original["lines"])==set(lines),"observations added/deleted without intake")
    for k,l in lines.items():
        require(original["lines"][k]=={a:l[a] for a in ("view","pixels","closed","locked")},"observation changed: "+k)
    return doc
def intake(config_path,out):
    import cv2
    import numpy as np
    from PIL import Image
    config=read(config_path);root=config_path.parent
    views={};lines={}
    for name,v in config["views"].items():
        require(name in AXES,"unsupported view")
        im=local(root,v["image"]);mk=local(root,v["mask"])
        # Keep paths relative to the output document, never copy or upload evidence.
        require(out.parent.resolve()==root.resolve(),"intake output must be alongside config")
        image=cv2.imread(str(im),cv2.IMREAD_COLOR);mask=cv2.imread(str(mk),cv2.IMREAD_GRAYSCALE)
        require(image is not None and mask is not None and image.shape[:2]==mask.shape,"image/mask size")
        require(set(np.unique(mask).tolist())<={0,255} and np.any(mask) and not np.all(mask),"binary foreground mask")
        h,w=mask.shape;require(max(h,w)<=4096,"maximum view size")
        views[name]={"image":{"path":v["image"],"sha256":sha(im)},"mask":{"path":v["mask"],"sha256":sha(mk)},
                     "size":[w,h],"origin_px":v["origin_px"],"px_per_m":v["px_per_m"],"role":v["role"],"min_iou":v.get("min_iou",.99)}
        contours,tree=cv2.findContours(mask,cv2.RETR_TREE,cv2.CHAIN_APPROX_NONE)
        for i,c in enumerate(contours):
            pts=c.reshape(-1,2).tolist()
            if len(pts)<2: continue
            lines[f"{name}.outline.{i}"]={"view":name,"pixels":pts,"closed":True,"locked":True,
                "kind":"silhouette","state":"confirmed","reason":"independent foreground mask boundary","part":None,
                "attributes":{"hole_candidate":bool(tree[0,i,3]>=0)}}
        # Import original polylines when available (e.g. TRACE03); otherwise keep Canny/Hough as candidates.
        if v.get("lines"):
            src=read(local(root,v["lines"]))
            polylines=src["lines"] if isinstance(src,dict) else src
            candidates=[(l["pixels"],bool(l.get("closed",False))) for l in polylines if l.get("kind") not in ("silhouette","silhouette_candidate")]
        else:
            gray=cv2.cvtColor(image,cv2.COLOR_BGR2GRAY)
            edge=cv2.Canny(cv2.GaussianBlur(gray,(3,3),0),45,120)
            edge=cv2.bitwise_and(edge,cv2.erode(mask,np.ones((3,3),np.uint8)))
            seg=cv2.HoughLinesP(edge,1,np.pi/180,18,minLineLength=8,maxLineGap=2)
            candidates=[] if seg is None else [([[int(a),int(b)],[int(c),int(d)]],False) for a,b,c,d in seg.reshape(-1,4)]
        for i,(pts,closed) in enumerate(candidates):
            lines[f"{name}.inner.{i}"]={"view":name,"pixels":pts,"closed":closed,"locked":False,
                "kind":"unknown","state":"candidate","reason":"","part":None,"attributes":{}}
    lock=out.with_name(out.stem+".observations.json")
    require(not out.exists() and not lock.exists(),"new revision output required")
    write(lock,{"views":views,"lines":{k:{a:l[a] for a in ("view","pixels","closed","locked")} for k,l in lines.items()}})
    doc={"format":FORMAT,"asset_id":config["asset_id"],"revision":config["revision"],"axes":"Blender_X_right_Y_back_Z_up",
        "views":views,"lines":lines,"observation_lock":{"path":lock.name,"sha256":sha(lock)},
        "points":{},"edges":{},"planes":[],"patches":[],"materials":config.get("materials",{}),"max_error_px":2.0}
    validate(doc,root);write(out,doc)
def candidates(doc,limit_px=3.0,top=8):
    require(0<limit_px<=50 and 1<=top<=20,"candidate bounds")
    # Candidate generation only. Pair endpoints by height in world units, respecting assigned parts.
    grouped={}
    for k,l in doc["lines"].items():
        if l["locked"] or l["closed"] or l["kind"] in {"shading","material","occlusion"} or l["state"]=="deferred": continue
        grouped.setdefault(l["view"],[]).append((k,l))
    result={}
    import bisect
    for av in grouped:
        for bv in grouped:
            if AXES[av][0]==AXES[bv][0] or AXES[av][0]!=0: continue
            va,vb=doc["views"][av],doc["views"][bv]
            scale=max(va["px_per_m"],vb["px_per_m"])
            tol=limit_px/scale
            indexed=sorted((min(height(l["pixels"][0],vb),height(l["pixels"][-1],vb)),k,l) for k,l in grouped[bv])
            heights=[x[0] for x in indexed]
            for ka,a in grouped[av]:
                za=[height(a["pixels"][i],va) for i in (0,-1)]
                low=min(za);rows=[]
                for _,kb,b in indexed[bisect.bisect_left(heights,low-tol):bisect.bisect_right(heights,low+tol)]:
                    if a["part"] and b["part"] and a["part"]!=b["part"]:continue
                    if a["kind"]!="unknown" and b["kind"]!="unknown" and a["kind"]!=b["kind"]:continue
                    zb=[height(b["pixels"][i],vb) for i in (0,-1)]
                    for reverse in (False,True):
                        z=zb[::-1] if reverse else zb
                        err=max(abs(x-y)*scale for x,y in zip(za,z))
                        if err<=limit_px:rows.append({"line":kb,"reverse":reverse,"height_error_px":err})
                rows.sort(key=lambda r:(r["height_error_px"],r["line"],r["reverse"]))
                if rows:result.setdefault(ka,[]).extend(rows[:top])
    for k in result:result[k]=sorted(result[k],key=lambda r:r["height_error_px"])[:top]
    return {"format":"SERA_SWM_MATCH_CANDIDATES_V1","matches":result,"automatic_confirmation":False,
        "limits":"Endpoint height and authored part/kind only; depth, occlusion and topology require review."}
def solve(doc):
    points=doc["points"];require(0<len(points)<=20000,"point count")
    parent={(k,a):(k,a) for k in points for a in range(3)}
    def root(k):
        while parent[k]!=k:
            parent[k]=parent[parent[k]];k=parent[k]
        return k
    for group in doc.get("equal_coordinates",[]):
        a=group["axis"];ids=group["points"]
        require(a in (0,1,2) and len(set(ids))>=2 and set(ids)<=points.keys(),"coordinate equality")
        for k in ids[1:]:parent[root((k,a))]=root((ids[0],a))
    terms={};locks={};obs={}
    for k,p in points.items():
        ident(k);obs[k]=[]
        for ref in p.get("observations",[]):
            l=doc["lines"][ref["line"]];i=ref["index"]
            require(type(i) is int and 0<=i<len(l["pixels"]),"observation index")
            name=l["view"];v=doc["views"][name];xy=point(l["pixels"][i],2)
            (ox,oy),s=calibrate(v);a,sign=AXES[name];w=number(ref.get("weight",1))
            require(w>0,"observation weight")
            obs[k].append((name,xy,ref))
            for ax,val in ((a,sign*(xy[0]-ox)/s),(2,(oy-xy[1])/s)):
                terms.setdefault(root((k,ax)),[]).append((val,w*s*s))
        for axis,value in p.get("fixed",{}).items():
            require(axis in ("x","y","z") and p.get("fixed_reason"),"fixed coordinate reason")
            r=root((k,"xyz".index(axis)));v=number(value)
            require(r not in locks or abs(locks[r]-v)<=1e-10,"inconsistent fixed values")
            locks[r]=v
    coords={};reports={};errors=[];limit=number(doc.get("max_error_px",2))
    require(0<=limit<=10,"projection tolerance")
    for k,p in points.items():
        xyz=[];sources=[]
        for a in range(3):
            r=root((k,a));t=terms.get(r,[])
            require(r in locks or t,"underdetermined point "+k+"/"+str(a))
            xyz.append(locks[r] if r in locks else sum(v*w for v,w in t)/sum(w for _,w in t))
            sources.append("fixed" if r in locks else "observed_or_shared")
        coords[k]=xyz;rows=[]
        for name,xy,ref in obs[k]:
            q=project(xyz,name,doc["views"][name]);err=math.dist(q,xy)
            rows.append({"line":ref["line"],"index":ref["index"],"view":name,"observed_px":xy,"projected_px":q,"error_px":err})
            errors.append(err)
            if doc["views"][name]["role"]=="protected":require(err<=limit,"protected observation conflict "+k+"/"+name)
        reports[k]={"xyz":xyz,"sources":sources,"observations":rows}
    return coords,{"points":reports,"mean_error_px":sum(errors)/len(errors) if errors else None,"max_error_px":max(errors) if errors else None}
def segment_dist(p,a,b):
    d=[b[i]-a[i] for i in range(len(p))];den=sum(x*x for x in d)
    t=max(0,min(1,sum((p[i]-a[i])*d[i] for i in range(len(p)))/den)) if den else 0
    return math.dist(p,[a[i]+t*d[i] for i in range(len(p))])
def edge_review(doc,coords):
    rows={};limit=number(doc.get("max_error_px",2))
    for k,e in doc["edges"].items():
        ident(k);ids=e["points"];kind=e["kind"];state=e["state"]
        require(kind in KINDS and state in STATES and len(ids)>=2 and set(ids)<=coords.keys(),"edge contract "+k)
        require(all(a!=b and math.dist(coords[a],coords[b])>1e-9 for a,b in zip(ids,ids[1:])),"collapsed edge "+k)
        if state=="confirmed":require(e.get("reason") and e.get("part"),"confirmed edge needs part/reason")
        if state=="confirmed" and kind not in NON_GEOMETRIC:require(e.get("observations") or e.get("inference_reason"),"missing structural evidence")
        obs=[]
        for ref in e.get("observations",[]):
            l=doc["lines"][ref["line"]]
            require(l["state"]=="confirmed" and l["kind"] in (kind,"silhouette") or state!="confirmed","confirm observation labels first")
            require(not l.get("part") or l["part"]==e.get("part"),"edge part mismatch")
            require(type(ref["start"]) is int and type(ref["end"]) is int,"line interval integer")
            a,b=sorted((ref["start"],ref["end"]));require(0<=a<b<len(l["pixels"]),"line interval")
            traced=l["pixels"][a:b+1];name=l["view"];proj=[project(coords[p],name,doc["views"][name]) for p in ids]
            # Both directions: original samples to projected polyline and projected samples to original.
            def dist(p,curve):return min(segment_dist(p,a,b) for a,b in zip(curve,curve[1:]))
            samples=[]
            for u,v in zip(proj,proj[1:]):
                n=max(1,math.ceil(math.dist(u,v)))
                require(n<=8192,"projection interval excessive")
                samples.extend([(u[0]+(v[0]-u[0])*j/n,u[1]+(v[1]-u[1])*j/n) for j in range(n+1)])
            require(len(samples)*len(traced)<=5000000,"edge review sample budget")
            vals=[dist(p,proj) for p in traced]+[dist(p,traced) for p in samples]
            err=max(vals)
            obs.append({"line":ref["line"],"view":name,"max_error_px":err,"mean_error_px":sum(vals)/len(vals),"projected_px":proj})
            if state=="confirmed" and doc["views"][name]["role"]=="protected":
                require(err<=limit,"protected structural line conflict "+k+"/"+name)
        rows[k]={"kind":kind,"state":state,"observations":obs}
    return rows
def main():
    ap=argparse.ArgumentParser(description=__doc__);sub=ap.add_subparsers(dest="cmd",required=True)
    for cmd in ("intake","candidates","solve","loops","compile","review"):
        p=sub.add_parser(cmd);p.add_argument("source",type=Path);p.add_argument("output",type=Path)
        if cmd=="review":
            p.add_argument("--actual",type=Path,required=True);p.add_argument("--blend",type=Path,required=True)
    a=ap.parse_args()
    if a.cmd=="intake":intake(a.source,a.output);return
    doc=validate(read(a.source),a.source.parent)
    if a.cmd=="candidates":write(a.output,candidates(doc));return
    coords,r=solve(doc);er=edge_review(doc,coords)
    if a.cmd=="solve":write(a.output,{"coordinates":coords,"point_review":r,"edge_review":er});return
    from semantic_surface import propose_loops,compile_project,review_mesh
    if a.cmd=="loops":write(a.output,propose_loops(doc,coords));return
    if a.cmd=="compile":compile_project(doc,coords,r,er,a.source,a.output);return
    actual=read(a.actual)
    require(sha(a.blend)==actual["blend_sha256"],"actual mesh capture does not match BLEND SHA")
    review_mesh(doc,coords,actual,a.source.parent,a.output)
if __name__=="__main__":main()
