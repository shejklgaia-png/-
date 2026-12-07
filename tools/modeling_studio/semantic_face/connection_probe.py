"""Analytic calibration coupon for the SFM production/transfer route.
Not a character model, aesthetic approval, or external reference image.
"""
import hashlib,json,sys
from pathlib import Path
from PIL import Image,ImageDraw
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/"semantic_wireframe"))
from semantic_wireframe import intake,read,write,sha

def main():
    out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=False)
    # Independent reference drawings: x width 64, y width 32, height 96 pixels.
    # Face regions and fixed camera geometry are analytic, not rendered from the output model.
    colors={"white":[.8,.82,.85],"dark":[.12,.14,.17],"amber":[.9,.62,.12]}
    sizes={"front":(32,16,96,112),"back":(32,16,96,112),"right":(48,16,80,112),"left":(48,16,80,112)}
    material={"front":"white","back":"white","right":"amber","left":"dark"}
    views={};regions={}
    for name,(a,b,c,d) in sizes.items():
        mk=Image.new("L",(128,128),0);ImageDraw.Draw(mk).rectangle((a,b,c,d),fill=255);mk.save(out/(name+"_mask.png"))
        im=Image.new("RGB",(128,128),(0,0,0))
        ImageDraw.Draw(im).rectangle((a,b,c,d),fill=tuple(round(x*255) for x in colors[material[name]]));im.save(out/(name+".png"))
        views[name]={"image":name+".png","mask":name+"_mask.png","origin_px":[64,64],"px_per_m":256,"role":"protected","min_iou":.99}
        regions[name+"_region"]={"view":name,"polygon":[[a,b],[c,b],[c,d],[a,d]],"state":"confirmed","kind":"physical","reason":"Analytic calibration drawing; exact known rectangle, not user-model approval"}
    write(out/"intake.json",{"asset_id":"sfm_connection_coupon","revision":"R01","views":views,"materials":{k:{"rgb":v} for k,v in colors.items()}})
    intake(out/"intake.json",out/"swm_intake.json")
    swm=read(out/"swm_intake.json")
    # World x = +/- 1/8; y = +/- 1/16; z = +/- 3/16 m.
    xyz=[[-.125,-.0625,-.1875],[.125,-.0625,-.1875],[.125,.0625,-.1875],[-.125,.0625,-.1875],[-.125,-.0625,.1875],[.125,-.0625,.1875],[.125,.0625,.1875],[-.125,.0625,.1875]]
    loops={"front":[0,1,5,4],"right":[1,2,6,5],"back":[2,3,7,6],"left":[3,0,4,7],"top":[4,5,6,7],"bottom":[3,2,1,0]}
    normals={"front":[0,-1,0],"right":[1,0,0],"back":[0,1,0],"left":[-1,0,0],"top":[0,0,1],"bottom":[0,0,-1]}
    swm["points"]={"p"+str(i):{"fixed":dict(zip("xyz",v)),"fixed_reason":"Analytic calibration coordinates"} for i,v in enumerate(xyz)}
    edges=sorted({tuple(sorted((a,b))) for f in loops.values() for a,b in zip(f,f[1:]+f[:1])})
    swm["edges"]={"e"+str(i):{"points":["p"+str(a),"p"+str(b)],"kind":"convex","state":"confirmed","part":"coupon","reason":"Known analytic coupon edge","inference_reason":"Analytic rectangle dimensions"} for i,(a,b) in enumerate(edges)}
    swm["patches"]=[{"id":"coupon","part":"coupon","state":"confirmed","reason":"Known analytic calibration solid","material":"white","evidence":list(views),"mode":"closed","faces":[{"id":name,"vertices":["p"+str(i) for i in f],"state":"confirmed","reason":"Analytic planar face"} for name,f in loops.items()]}]
    write(out/"swm.json",swm)
    write(out/"regions.json",{"format":"SERA_SFM_REGIONS_V1","swm_sha256":sha(out/"swm.json"),"regions":regions})
    faces={}
    for name in loops:
        # Fix normals but solve offsets jointly with shared vertices.
        faces[name]={"state":"confirmed","reason":"Analytic calibration face","part":"coupon","role":"primary" if name in views else "end","surface":"plane","material":material.get(name,"dark"),"origin":"observed" if name in views else "inferred","patch_faces":["coupon/"+name],"normal":normals[name],"offset_m":None,"plane_reason":"Known orthogonal calibration geometry","regions":[name+"_region"] if name in views else [],"min_iou":.99}
    write(out/"sfm.json",{"format":"SERA_SFM_V1","swm":{"path":"swm.json","sha256":sha(out/"swm.json")},"regions":{"path":"regions.json","sha256":sha(out/"regions.json")},"faces":faces,"intersection_pairs":[["front","right"],["front","top"]]})
if __name__=="__main__":main()
