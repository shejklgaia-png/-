"""Evaluate manual armor-only target masks at fixed calibrated cameras."""
import json,sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
root=Path(sys.argv[1])
meta=json.loads((Path(__file__).parent/"reviews/type_s_r15_forearm_mask.json").read_text())
proj=json.loads((root/"projections.json").read_text())
out=root/"forearm_mask_review"
out.mkdir(exist_ok=False)
report={}
for view,poly in meta["manual_armor_masks"].items():
    p=proj[view]
    im=Image.open(root/(view+".png")).convert("RGBA")
    n=im.width
    assert im.height==n and abs(p["ortho_scale"]-.25)<1e-6
    assert abs(p["target"][2]+.091875)<1e-6
    cx=meta["calibration"][{"front":"front_center_px","right":"right_center_px","back":"back_center_px"}[view]]
    scale=meta["calibration"]["meters_per_pixel"]*n/p["ortho_scale"]
    points=[(n/2+(x-cx)*scale,n/2+(y-604.5)*scale) for x,y in poly]
    ref=Image.new("L",(n,n))
    ImageDraw.Draw(ref).polygon(points,fill=255)
    actual=im.getchannel("A").point(lambda a:255 if a>127 else 0)
    common=ImageChops.darker(ref,actual)
    union=ImageChops.lighter(ref,actual)
    missing=ImageChops.subtract(ref,actual)
    extra=ImageChops.subtract(actual,ref)
    count=lambda m:m.histogram()[255]
    b0,b1=ref.getbbox(),actual.getbbox()
    if b1 is None or b1[0]<=0 or b1[1]<=0 or b1[2]>=n or b1[3]>=n:
        raise ValueError(view+': clipped or empty render; silhouette comparison invalid')
    ratio=lambda b:(b[2]-b[0])/(b[3]-b[1])
    report[view]={"iou":count(common)/count(union),"target_bbox":b0,"render_bbox":b1,"width_height_relative_error":abs(ratio(b1)/ratio(b0)-1),"missing_pixels":count(missing),"extra_pixels":count(extra),"feature_points":"not yet evaluated; manual review required"}
    rgb=Image.merge("RGB",(ImageChops.lighter(common,missing),common,ImageChops.lighter(common,extra)))
    ref.save(out/(view+"_target.png"))
    actual.save(out/(view+"_actual.png"))
    rgb.save(out/(view+"_overlay.png"))
(out/"report.json").write_text(json.dumps({"protocol":"fixed camera / manual armor-only mask, red missing blue extra white overlap","views":report,"aesthetic_acceptance":"pending","landmark_acceptance":"pending","limitations":"manual mask and inferred depth; no frame-fit or motion approval"},indent=2)+"\n")
