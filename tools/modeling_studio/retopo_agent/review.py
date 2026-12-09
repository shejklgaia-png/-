"""CPU orthographic face-ID review from actual tessellated mesh inspection.
Same camera and scale for original/candidate. Diagnostic, not game shading.
"""
import argparse,json,hashlib
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

VIEWS={"front":(0,-1,0),"back":(0,1,0),"right":(1,0,0),"left":(-1,0,0),"top":(0,0,1),"bottom":(0,0,-1),"oblique":(1,-1,.7)}
def world(row,matrix):
    t=np.asarray(matrix,float)
    def trans(x):
        x=np.asarray(x,float)
        return x@t[:3,:3].T+t[:3,3]
    return [(x["face"],trans(x["xyz"])) for x in row["triangles"]],[(f["id"],trans(f["xyz"])) for f in row["faces"]]
def axes(v):
    z=np.array(v,dtype=float); z/=np.linalg.norm(z)
    up=np.array([0.,0.,1.]) if abs(z[2])<.99 else np.array([0.,1.,0.])
    x=np.cross(up,z); x/=np.linalg.norm(x)
    y=np.cross(z,x)
    return np.stack([x,-y,z],axis=1)
def raster(tris,faces,basis,center,scale,size):
    depth=np.full((size,size),-np.inf); ids=np.zeros((size,size),np.int32)
    shade=np.zeros((size,size),np.float32)
    def proj(x):
        y=(x-center)@basis
        y[:,:2]=y[:,:2]*scale+size/2
        return y
    for fid,xyz in tris:
        t=proj(xyz); a,b,c=t
        den=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(den)<1e-10: continue
        lo=np.maximum(np.floor(t[:,:2].min(0)).astype(int),0)
        hi=np.minimum(np.ceil(t[:,:2].max(0)).astype(int),size-1)
        if np.any(lo>hi): continue
        xx,yy=np.meshgrid(np.arange(lo[0],hi[0]+1)+.5,np.arange(lo[1],hi[1]+1)+.5)
        u=((xx-a[0])*(c[1]-a[1])-(yy-a[1])*(c[0]-a[0]))/den
        v=((b[0]-a[0])*(yy-a[1])-(b[1]-a[1])*(xx-a[0]))/den
        zz=a[2]+u*(b[2]-a[2])+v*(c[2]-a[2])
        sl=np.s_[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
        good=(u>=-1e-8)&(v>=-1e-8)&(u+v<=1+1e-8)&(zz>depth[sl])
        n=np.cross(xyz[1]-xyz[0],xyz[2]-xyz[0]); ln=np.linalg.norm(n)
        if ln<1e-12: continue
        light=np.array([-.3,-.5,.8]); light/=np.linalg.norm(light)
        lum=.42+.58*max(0,float((n/ln@basis)@light))
        depth[sl][good]=zz[good]; ids[sl][good]=fid+1; shade[sl][good]=lum
    mask=ids!=0
    rgb=np.full((size,size,3),[37,46,55],np.uint8)
    rgb[mask]=np.clip(shade[mask,None]*np.array([216,226,235]),0,255).astype(np.uint8)
    edges=np.zeros_like(mask); edges[1:]|=ids[1:]!=ids[:-1]; edges[:,1:]|=ids[:,1:]!=ids[:,:-1]
    rgb[edges&mask]=[20,30,40]
    im=Image.fromarray(rgb); labels=im.copy(); draw=ImageDraw.Draw(labels)
    # Label only visible faces with enough space; exact per-pixel IDs always in .npy.
    for fid,_ in faces:
        yy,xx=np.where(ids==fid+1)
        if len(xx)<250: continue
        x,y=xx.mean(),yy.mean()
        j=np.argmin((xx-x)**2+(yy-y)**2)
        draw.text((int(xx[j]),int(yy[j])),str(fid),anchor="mm",fill="white",stroke_width=1,stroke_fill="black")
    return ids,im,labels
def main():
    p=argparse.ArgumentParser();p.add_argument("report",type=Path);p.add_argument("out",type=Path);p.add_argument("--size",type=int,default=768);a=p.parse_args()
    if not 128<=a.size<=2048: raise ValueError("Resolution")
    r=json.loads(a.report.read_text()); a.out.mkdir(parents=True,exist_ok=False)
    models={"reference":world(r["reference"],r["reference_matrix"])}
    if "candidate" in r: models["candidate"]=world(r["candidate"],r["candidate_matrix"])
    xyz=np.concatenate([v for model in models.values() for _,v in model[0]])
    center=(xyz.min(0)+xyz.max(0))/2; radius=np.max(np.linalg.norm(xyz-center,axis=1))
    if radius<=0:raise ValueError("Empty extent")
    result={"format":"SERA_RETOPO_REVIEW_V3","report_sha256":hashlib.sha256(a.report.read_bytes()).hexdigest(),"source_sha256":r["source_sha256"],"approved":False,"views":{},"resolution":a.size,"limits":"CPU diagnostic, exact tessellated input geometry, no game shading or visual approval"}
    for name,v in VIEWS.items():
        basis=axes(v);scale=.45*a.size/radius
        ids={}
        for kind,(tri,faces) in models.items():
            f,im,labels=raster(tri,faces,basis,center,scale,a.size);ids[kind]=f
            im.save(a.out/f"{name}_{kind}.png");labels.save(a.out/f"{name}_{kind}_labels.png")
            np.save(a.out/f"{name}_{kind}_ids.npy",f,allow_pickle=False)
        info={"basis":basis.tolist(),"center":center.tolist(),"pixels_per_unit":scale}
        if "candidate" in ids:
            x,y=ids["reference"]>0,ids["candidate"]>0
            union=int((x|y).sum()); info["iou"]=int((x&y).sum())/union if union else None
            info["missing_pixels"]=int((x&~y).sum());info["excess_pixels"]=int((y&~x).sum())
            diff=np.zeros((a.size,a.size,3),np.uint8);diff[x&y]=[180,180,180];diff[x&~y]=[240,70,50];diff[y&~x]=[50,150,255]
            Image.fromarray(diff).save(a.out/f"{name}_difference.png")
        result["views"][name]=info
    (a.out/"review.json").write_text(json.dumps(result,indent=2))
if __name__=="__main__":main()
