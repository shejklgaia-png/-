"""Texsta material-map fallback for explicitly authored 1024px material masks.
This is not Material Maker. Never changes albedo or approved source assets.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image

SIZE=1024
def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()
def scalar(value):
    if isinstance(value,bool) or not isinstance(value,(int,float)) or not math.isfinite(value) or not 0<=value<=1:
        raise ValueError("Material scalar must be in [0,1]")
    return int(round(value*255))
def read_mask(path):
    with Image.open(path) as im:
        if im.size!=(SIZE,SIZE) or im.mode!="L":
            raise ValueError("Mask must be 1024px single-channel grayscale")
        a=np.array(im)
    if not np.isin(a,[0,255]).all():
        raise ValueError("Masks must be binary; do not silently reinterpret edges")
    return a==255

def bake(planpath,basepath,out):
    planpath,basepath,out=map(lambda p:Path(p).resolve(),(planpath,basepath,out))
    if planpath.suffix.lower()!=".json" or out.exists():raise ValueError("New output directory required")
    before={str(p):sha(p) for p in (planpath,basepath)}
    plan=json.loads(planpath.read_text(encoding="utf-8"))
    if plan.get("format")!="SERA_TEXSTA_MATERIAL_MAPS_V1":
        raise ValueError("Unknown material plan")
    with Image.open(basepath) as im:
        if im.size!=(SIZE,SIZE) or im.mode not in ("RGB","RGBA"):
            raise ValueError("Base albedo must be RGB/RGBA 1024px")
        base=np.array(im)
    material=plan["default"]
    channels=("occlusion","roughness","metallic")
    maps={c:np.full((SIZE,SIZE),scalar(material[c]),dtype=np.uint8) for c in channels}
    occupied=np.zeros((SIZE,SIZE),bool); source_paths=[planpath,basepath]
    counts=[]
    for row in plan.get("regions",[]):
        name=row["name"]
        if not isinstance(name,str) or not name.strip():raise ValueError("Name required")
        rel=Path(row["mask"])
        maskpath=(planpath.parent/rel).resolve()
        if rel.is_absolute() or not maskpath.is_relative_to(planpath.parent):raise ValueError("Mask path outside plan directory")
        source_paths.append(maskpath)
        before.setdefault(str(maskpath),sha(maskpath))
        mask=read_mask(maskpath)
        if np.any(mask&occupied) or not np.any(mask):raise ValueError("Overlapping or empty authored material mask: "+name)
        occupied|=mask
        for c in channels:maps[c][mask]=scalar(row[c])
        counts.append({"name":name,"pixels":int(mask.sum())})
    if before!={str(p):sha(p) for p in source_paths}:raise RuntimeError("Source changed during preparation")
    out.mkdir(parents=True,exist_ok=False)
    Image.fromarray(base).save(out/"albedo.png")
    for c,a in maps.items():Image.fromarray(a).save(out/(c+".png"))
    Image.fromarray(np.stack([maps[c] for c in channels],axis=-1)).save(out/"orm.png")
    if before!={str(p):sha(p) for p in source_paths}:raise RuntimeError("Source changed; quarantine output")
    with Image.open(out/"albedo.png") as im:
        if not np.array_equal(np.asarray(im),base):raise RuntimeError("Albedo changed")
    data={"format":"SERA_TEXSTA_MATERIAL_EVIDENCE_V1","source_sha256":before,
          "size":[SIZE,SIZE],"regions":counts,"default_pixels":int((~occupied).sum()),
          "outputs":{p.name:sha(p) for p in sorted(out.glob("*.png"))},
          "quality_approved":False,"status":"candidate_pending_visual",
          "limits":["Authored scalar masks only; no procedural graph evaluation or automatic normal/height synthesis",
                    "ORM RGB=occlusion,roughness,metallic; import as data textures",
                    "No automatic texture assignment or native visual approval"]}
    (out/"material_evidence.json").write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding="utf-8")
    return data
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("plan",type=Path);p.add_argument("albedo",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args();print(json.dumps(bake(a.plan,a.albedo,a.output),ensure_ascii=False))
