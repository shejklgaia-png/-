"""Orthographic CPU z-buffer review. Visibility/normal/depth/face ID, no generated imagery."""
import numpy as np
from PIL import Image
from face_graph import require,source_file,AXES
from semantic_wireframe import project
from scipy.ndimage import binary_erosion,distance_transform_edt

def raster(parts,labels,view,v,ids):
    w,h=v["size"];zbuf=np.full((h,w),-np.inf,np.float32);face=np.zeros((h,w),np.uint16);normal=np.zeros((h,w,3),np.float32)
    # front camera at -Y, right at +X, back +Y, left -X.
    depth_axis,sign={"front":(1,-1),"back":(1,1),"right":(0,1),"left":(0,-1)}[view]
    for part in parts:
        pts=np.asarray(part["vertices"]);xy=np.asarray([project(p,view,v) for p in pts]);depth=sign*pts[:,depth_axis]
        for f,tag in zip(part["faces"],labels[part["name"]]):
            for i in range(1,len(f)-1):
                tri=[f[0],f[i],f[i+1]];a,b,c=xy[tri];den=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
                if abs(den)<1e-10:continue
                x0=max(0,int(np.floor(min(a[0],b[0],c[0]))));x1=min(w-1,int(np.ceil(max(a[0],b[0],c[0]))))
                y0=max(0,int(np.floor(min(a[1],b[1],c[1]))));y1=min(h-1,int(np.ceil(max(a[1],b[1],c[1]))))
                if x1<x0 or y1<y0:continue
                yy,xx=np.mgrid[y0:y1+1,x0:x1+1];u=((xx-a[0])*(c[1]-a[1])-(yy-a[1])*(c[0]-a[0]))/den
                t=((b[0]-a[0])*(yy-a[1])-(b[1]-a[1])*(xx-a[0]))/den
                zz=(1-u-t)*depth[tri[0]]+u*depth[tri[1]]+t*depth[tri[2]]
                sl=np.s_[y0:y1+1,x0:x1+1];keep=(u>=-1e-8)&(t>=-1e-8)&(u+t<=1+1e-8)&(zz>zbuf[sl]+1e-8)
                if not keep.any():continue
                n=np.cross(pts[tri[1]]-pts[tri[0]],pts[tri[2]]-pts[tri[0]]);ln=np.linalg.norm(n)
                if ln<1e-12:continue
                zbuf[sl][keep]=zz[keep];face[sl][keep]=ids[tag];normal[sl][keep]=n/ln
    return face,zbuf,normal
def boundary(mask):return mask&~binary_erosion(mask)
def scores(a,b):
    union=int((a|b).sum())
    iou=float((a&b).sum()/union) if union else None
    ea,eb=boundary(a),boundary(b)
    distances=np.concatenate((distance_transform_edt(~eb)[ea],distance_transform_edt(~ea)[eb])) if ea.any() and eb.any() else np.array([])
    return {"iou":iou,"missing_px":int((a&~b).sum()),"excess_px":int((b&~a).sum()),"boundary_mean_px":float(distances.mean()) if len(distances) else None,"boundary_p95_px":float(np.percentile(distances,95)) if len(distances) else None}
def review(doc,swm,records,parts,labels,root,out):
    ids={f:i+1 for i,f in enumerate(sorted(doc["faces"]))};ids.update({"@inner":len(ids)+1,"@wall":len(ids)+2})
    require(len(ids)<65535,"face ID limit")
    palette=np.zeros((max(ids.values())+1,3),np.uint8)
    for f,i in ids.items():palette[i]=[(71*i+43)%191+40,(113*i+23)%191+40,(149*i+11)%191+40]
    result={};passed=True
    for name,v in swm["views"].items():
        face,z,n=raster(parts,labels,name,v,ids);mask=face>0
        with Image.open(source_file(root,v["mask"])) as im:ref=np.asarray(im.convert("L"))>0
        with Image.open(source_file(root,v["image"])) as im:rgb=np.array(im.convert("RGB"))
        sil=scores(ref,mask);sil_ok=sil["iou"] is not None and sil["iou"]>=v.get("min_iou",.99)
        if v["role"]=="protected":passed &= sil_ok
        Image.fromarray(face).save(out/(name+"_face_ids.png"));Image.fromarray(palette[face]).save(out/(name+"_face_color.png"))
        normals=np.clip((n+1)*127.5,0,255).astype(np.uint8);normals[~mask]=0
        Image.fromarray(normals).save(out/(name+"_normal.png"))
        np.save(out/(name+"_depth_m.npy"),z,allow_pickle=False)
        dep=np.zeros(mask.shape,np.uint8)
        if mask.any():
            zz=z[mask];dep[mask]=np.clip(40+215*(zz-zz.min())/max(1e-9,float(zz.max()-zz.min())),0,255)
        Image.fromarray(dep).save(out/(name+"_depth.png"))
        ridge=np.zeros(mask.shape,bool)
        ridge[1:]|=(face[1:]!=face[:-1]);ridge[:,1:]|=(face[:,1:]!=face[:,:-1])
        # ID boundaries include occlusion and material/region edges, not exclusively physical ridges.
        Image.fromarray((ridge*255).astype(np.uint8)).save(out/(name+"_id_boundaries.png"))
        ignore=np.zeros(mask.shape,bool)
        for r,m in records.values():
            if r["view"]==name and r["kind"]=="ignore":ignore|=m
        diff=rgb.copy();diff[ref&~mask]=[40,150,255];diff[mask&~ref]=[255,100,30]
        face_rows={}
        for fid,f in doc["faces"].items():
            selected=[records[r][1] for r in f.get("regions",[]) if records[r][0]["view"]==name]
            if not selected:continue
            expected=np.logical_or.reduce(selected)&~ignore;pred=(face==ids[fid])&~ignore
            row=scores(expected,pred);limit=float(f.get("min_iou",.9));require(0<limit<=1,"face IoU tolerance")
            ok=row["iou"] is not None and row["iou"]>=limit;row.update({"within_limit":ok,"min_iou":limit})
            if v["role"]=="protected":passed &= ok
            diff[expected&~pred&mask]=[200,40,210];face_rows[fid]=row
        Image.fromarray(diff).save(out/(name+"_difference.png"))
        result[name]={"role":v["role"],"silhouette":sil,"silhouette_within_limit":sil_ok,"faces":face_rows}
    return {"passed":bool(passed),"views":result,"face_ids":ids,"aesthetic_review":"pending","limits":"CPU calibrated z-buffer, fan triangulation for display only, pixel samples. Unobserved regions not face-scored. Not Godot rendering or collision approval."}
