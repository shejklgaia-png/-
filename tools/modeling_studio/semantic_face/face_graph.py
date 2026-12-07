"""SFM: logical face graph and immutable per-view region evidence."""
import sys, math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/"semantic_wireframe"))
from semantic_wireframe import require,read,write,sha,ident,point,number,validate,source_file,AXES
import numpy as np
from PIL import Image
from shapely.geometry import Polygon

FORMAT="SERA_SFM_V1"
ROLES={"primary","bevel","return","end","recess","frame","joint","detail","hidden"}
def load(path):
    doc=read(path);root=path.parent
    require(doc["format"]==FORMAT,"SFM format")
    swmp=source_file(root,doc["swm"])
    swm=validate(read(swmp),swmp.parent)
    require(swmp.parent.resolve()==root.resolve(),"SWM must be next to SFM project")
    faces=doc["faces"];require(0<len(faces)<=2000,"logical face count")
    authored={}
    for patch in swm["patches"]:
        for row in patch["faces"]:
            k=patch["id"]+"/"+row["id"];require(k not in authored,"duplicate patch face")
            authored[k]=(patch,row)
    mapping={};members={}
    for fid,f in faces.items():
        ident(fid);require(f["state"]=="confirmed" and f.get("reason"),"face confirmation and reason required")
        require(f["role"] in ROLES and f["surface"]=="plane","only explicit planar logical faces supported")
        require(f["material"] in swm["materials"],"face material")
        require(f.get("origin") in ("observed","inferred","mixed"),"face provenance")
        require(f.get("patch_faces") and len(set(f["patch_faces"]))==len(f["patch_faces"]),"face membership")
        ids=set()
        for k in f["patch_faces"]:
            require(k in authored and k not in mapping,"face membership conflict: "+k)
            patch,row=authored[k]
            require(patch["part"]==f["part"],"part mismatch")
            mapping[k]=fid;ids.update(row["vertices"])
        require(len(ids)>=3 and ids<=swm["points"].keys(),"logical face vertices")
        members[fid]=sorted(ids)
        n=point(f["normal"],3);require(abs(math.hypot(*n)-1)<1e-6,"unit normal required")
        if f.get("offset_m") is not None:number(f["offset_m"])
        require(bool(f.get("plane_reason")),"plane evidence required")
    require(set(mapping)==set(authored),"every authored outer face requires a logical face ID")
    # A physical face may have several disconnected visible regions, but each pixel has one owner.
    regions=read(source_file(root,doc["regions"]));require(regions["format"]=="SERA_SFM_REGIONS_V1","region format")
    require(regions["swm_sha256"]==doc["swm"]["sha256"],"region source differs from SWM revision")
    masks={};owners={};records={};used=set();pixel_budget=0
    from PIL import ImageDraw
    for rid,r in regions["regions"].items():
        ident(rid);name=r["view"];v=swm["views"][name];w,h=v["size"]
        require(r["state"]=="confirmed" and r.get("reason"),"region must be manually confirmed")
        require(r["kind"] in ("physical","ignore"),"region kind")
        pixel_budget+=w*h;require(pixel_budget<=64000000,"region raster budget; use cropped part-level views")
        poly=[point(p,2) for p in r["polygon"]];holes=[[point(p,2) for p in hole] for hole in r.get("holes",[])]
        require(len(poly)>=3 and all(0<=x<w and 0<=y<h for loop in [poly]+holes for x,y in loop),"region bounds")
        geom=Polygon(poly,holes);require(geom.is_valid and geom.area>0,"invalid region polygon")
        im=Image.new("1",(w,h));d=ImageDraw.Draw(im);d.polygon(poly,fill=1)
        for hole in holes:d.polygon(hole,fill=0)
        mask=np.asarray(im,dtype=bool);require(mask.any(),"empty region")
        if name not in owners:owners[name]=np.zeros((h,w),bool)
        if name not in masks:
            with Image.open(source_file(root,v["mask"])) as fg:masks[name]=np.asarray(fg.convert("L"))>0
        require(not (mask&~masks[name]).any(),"region outside independent silhouette: "+rid)
        # Shared raster boundary pixels are allowed (one-pixel line); interiors cannot overlap.
        from scipy.ndimage import binary_erosion
        interior=binary_erosion(mask)
        require(not (interior&owners[name]).any(),"region interiors overlap")
        owners[name]|=interior
        records[rid]=(r,mask)
    for fid,f in faces.items():
        ids=f.get("regions",[]);require(len(set(ids))==len(ids),"duplicate region association")
        for rid in ids:
            require(rid in records and records[rid][0]["kind"]=="physical" and rid not in used,"invalid/duplicate physical region")
            used.add(rid)
        if f["origin"]=="observed":require(bool(ids),"observed face lacks region")
    require(used=={rid for rid,(r,_) in records.items() if r["kind"]=="physical"},"unassigned physical region")
    # Connectivity is derived from explicit shared SWM edges; no image-only adjacency promoted.
    edges={}
    for k,(p,r) in authored.items():
        for a,b in zip(r["vertices"],r["vertices"][1:]+r["vertices"][:1]):
            edges.setdefault((p["id"],*sorted((a,b))),set()).add(mapping[k])
    adjacency={fid:sorted({g for fs in edges.values() if fid in fs for g in fs if g!=fid}) for fid in faces}
    return doc,swm,members,mapping,records,adjacency

def extract(swm_path,out,step=24):
    """CPU watershed candidates; manually select/merge/split before physical association."""
    import cv2
    swm=validate(read(swm_path),swm_path.parent);out.mkdir(parents=True,exist_ok=False)
    require(6<=step<=128,"seed spacing")
    result={}
    for name,v in swm["views"].items():
        im=cv2.imread(str(source_file(swm_path.parent,v["image"])));fg=cv2.imread(str(source_file(swm_path.parent,v["mask"])),0)>0
        h,w=fg.shape;markers=np.zeros((h,w),np.int32);markers[~fg]=1
        # Strong gradients are not seeds; place seeds in low-gradient neighborhoods.
        g=cv2.magnitude(cv2.Sobel(cv2.cvtColor(im,cv2.COLOR_BGR2GRAY),cv2.CV_32F,1,0),cv2.Sobel(cv2.cvtColor(im,cv2.COLOR_BGR2GRAY),cv2.CV_32F,0,1))
        count=2
        for y in range(0,h,step):
            for x in range(0,w,step):
                box=(slice(y,min(y+step,h)),slice(x,min(x+step,w)))
                ok=fg[box];a=np.where(ok,g[box],np.inf)
                if not ok.any():continue
                require(count<30000,"too many region seeds")
                yy,xx=np.unravel_index(a.argmin(),a.shape);markers[y+yy,x+xx]=count;count+=1
        require(count<=30000,"too many region seeds")
        labels=cv2.watershed(im,markers);labels[(labels<2)|~fg]=0
        np.save(out/(name+"_labels.npy"),labels,allow_pickle=False)
        overlay=im.copy();overlay[(labels==0)&fg]=(0,165,255)
        cv2.imwrite(str(out/(name+"_boundaries.png")),overlay)
        rows=[]
        # Bound processing by image-sized bounding rectangles using connectedComponents stats per label via indexed reduction.
        yy,xx=np.where(labels>0);ll=labels[yy,xx]
        minsx=np.full(count,w);minsy=np.full(count,h);maxsx=np.zeros(count,int);maxsy=np.zeros(count,int)
        np.minimum.at(minsx,ll,xx);np.minimum.at(minsy,ll,yy);np.maximum.at(maxsx,ll,xx);np.maximum.at(maxsy,ll,yy)
        for i in np.unique(ll):
            x0,y0,x1,y1=int(minsx[i]),int(minsy[i]),int(maxsx[i])+1,int(maxsy[i])+1
            m=(labels[y0:y1,x0:x1]==i).astype(np.uint8)
            cs,tree=cv2.findContours(m,cv2.RETR_CCOMP,cv2.CHAIN_APPROX_SIMPLE)
            for j,c in enumerate(cs):
                if tree[0,j,3]>=0 or cv2.contourArea(c)<4:continue
                def coords(c):return (c.reshape(-1,2)+[x0,y0]).tolist()
                holes=[coords(c2) for j2,c2 in enumerate(cs) if tree[0,j2,3]==j and len(c2)>=3]
                rows.append({"id":f"{name}.{int(i)}.{j}","view":name,"polygon":coords(c),"holes":holes,"state":"candidate","kind":"physical","reason":""})
        result[name]=rows
    write(out/"region_candidates.json",{"format":"SERA_SFM_REGION_CANDIDATES_V1","swm_sha256":sha(swm_path),"views":result,"limits":"Watershed oversegments; not physical faces. Manual review required."})

def match(doc,swm,records):
    """Cross-axis visible-region height overlap candidate ranking, no confirmation."""
    from semantic_wireframe import height
    rows={}
    for rid,(r,_) in records.items():
        if r["kind"]!="physical":continue
        a=r["view"];av=swm["views"][a];za=[height(p,av) for p in r["polygon"]];lo,hi=min(za),max(za)
        found=[]
        for sid,(s,_) in records.items():
            b=s["view"]
            if s["kind"]!="physical" or b==a or AXES[b][0]==AXES[a][0]:continue
            zb=[height(p,swm["views"][b]) for p in s["polygon"]];l,h=min(zb),max(zb)
            union=max(hi,h)-min(lo,l);score=max(0,min(hi,h)-max(lo,l))/union if union>0 else 0
            if score>.25:found.append({"region":sid,"height_overlap":score})
        rows[rid]=sorted(found,key=lambda q:-q["height_overlap"])[:8]
    return {"candidates":rows,"automatic_confirmation":False,"limits":"Height overlap only; verify projected orientation, topology and occlusion manually."}
