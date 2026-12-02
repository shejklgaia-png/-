"""V5.1 pixel-level geometry cues; user/AI authored ROIs, not semantic segmentation.
The image stays local. Only observations and source SHA may be passed to the planner.
"""
import argparse,json,hashlib,math
from pathlib import Path
from quad_authoring import require

FORMAT="SERA_CONCEPT_CUES_V51"
def scan(image,regions):
    import cv2
    import numpy as np
    raw=image.read_bytes()
    img=cv2.imdecode(np.frombuffer(raw,dtype=np.uint8),cv2.IMREAD_COLOR)
    require(img is not None,"invalid image")
    height,width=img.shape[:2]
    require(regions["format"]=="SERA_CONCEPT_ROIS_V1","ROI format")
    require(regions["source_sha256"]==hashlib.sha256(raw).hexdigest(),"source hash mismatch")
    rows=[]
    ids=set()
    for region in regions["regions"]:
        name=region["id"];x0,y0,x1,y1=region["bbox_px"]
        require(name not in ids and region["view"] in ("front","right","back","top"),"ROI identity")
        ids.add(name)
        require(all(type(v) is int for v in (x0,y0,x1,y1)) and 0<=x0<x1<=width and 0<=y0<y1<=height and min(x1-x0,y1-y0)>=16,"invalid ROI")
        g=cv2.cvtColor(img[y0:y1,x0:x1],cv2.COLOR_BGR2GRAY)
        blur=cv2.GaussianBlur(g,(5,5),1.1)
        edge=cv2.Canny(blur,45,120)
        minlen=max(8,int(min(g.shape)*.18))
        raw_lines=cv2.HoughLinesP(edge,1,np.pi/180,threshold=max(8,minlen//2),minLineLength=minlen,maxLineGap=4)
        lines=[]
        if raw_lines is not None:
            for x,y,u,v in raw_lines[:,0,:]:
                length=math.hypot(int(u-x),int(v-y))
                lines.append({"points_px":[[int(x)+x0,int(y)+y0],[int(u)+x0,int(v)+y0]],"length_px":round(length,3),"angle_deg":round(math.degrees(math.atan2(int(v-y),int(u-x)))%180,3)})
        lines=sorted(lines,key=lambda x:(-x["length_px"],x["points_px"]))[:64]
        circles=[]
        radius_max=int(min(g.shape)*.49)
        raw_c=cv2.HoughCircles(blur,cv2.HOUGH_GRADIENT,dp=1.0,minDist=max(8,min(g.shape)//4),param1=120,param2=14,minRadius=max(4,int(min(g.shape)*.12)),maxRadius=radius_max)
        if raw_c is not None:
            for x,y,r in raw_c[0]:
                # Fraction of sample angles supported by edge pixels, not calibrated probability.
                hits=0
                for a in np.linspace(0,2*np.pi,72,endpoint=False):
                    xx=int(round(x+r*np.cos(a)));yy=int(round(y+r*np.sin(a)))
                    if 1<=xx<g.shape[1]-1 and 1<=yy<g.shape[0]-1 and np.any(edge[yy-1:yy+2,xx-1:xx+2]):hits+=1
                circles.append({"center_px":[round(float(x)+x0,2),round(float(y)+y0,2)],"radius_px":round(float(r),2),"edge_support":round(hits/72,3)})
        rows.append({"id":name,"view":region["view"],"bbox_px":region["bbox_px"],"lines":lines,"circles":sorted(circles,key=lambda c:-c["edge_support"])[:16]})
    return {"format":FORMAT,"source_sha256":regions["source_sha256"],"image_size":[width,height],"regions":rows,"limits":"Hough cues only; shading, outlines, grid, lettering and occlusion may produce false positives. No semantic labels or confirmed hidden geometry."}
def main():
    p=argparse.ArgumentParser();p.add_argument("image",type=Path);p.add_argument("regions",type=Path);p.add_argument("output",type=Path);a=p.parse_args()
    a.output.write_text(json.dumps(scan(a.image,json.loads(a.regions.read_text())),ensure_ascii=False,indent=2)+"\n")
if __name__=="__main__":main()
