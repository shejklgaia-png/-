"""Generate explicit signed hinge-angle references from filtered landmarks.
No rig application. Axis is expressed in the declared landmark coordinate system.
"""
import hashlib,json,math
from pathlib import Path
import numpy as np
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def convert(folder,mapping,out):
    folder,mapping,out=map(Path,(folder,mapping,out))
    r=json.loads((folder/"receipt.json").read_text());d=json.loads(mapping.read_text())
    if d.get("format")!="SERA_MOTION_HINGE_REFERENCE_V1" or d.get("coordinate_system")!=r["coordinate_system"]:raise ValueError("Explicit matching coordinate system required")
    names=r["landmarks"];a=np.load(folder/"filtered.npy",allow_pickle=False);held=np.load(folder/"held.npy",allow_pickle=False);reacquired=np.load(folder/"reacquired.npy",allow_pickle=False)
    if a.shape!=(r["frames"],len(names),3) or held.shape!=a.shape[:2] or reacquired.shape!=held.shape or not np.isfinite(a).all():raise ValueError("Invalid filtered data")
    rows=[];ids=set()
    for h in d["hinges"]:
        name=h["id"]
        if not isinstance(name,str) or not name or name in ids:raise ValueError("Unique hinge IDs required")
        ids.add(name)
        j=[names.index(h[k]) for k in ("proximal","joint","distal")]
        if len(set(j))!=3:raise ValueError("Three distinct points required")
        axis=np.asarray(h["axis"],float);norm=np.linalg.norm(axis)
        if axis.shape!=(3,) or not np.isfinite(axis).all() or abs(norm-1)>1e-6:raise ValueError("Explicit normalized hinge axis required")
        u=a[:,j[1]]-a[:,j[0]];v=a[:,j[2]]-a[:,j[1]]
        lengths=[np.linalg.norm(x,axis=1) for x in (u,v)]
        if min(x.min() for x in lengths)<1e-6:raise ValueError("Zero-length link")
        # Signed bend relative to straight links; reject out-of-plane observations rather than hiding them.
        residual=np.maximum(abs(u@axis)/lengths[0],abs(v@axis)/lengths[1])
        up=u-(u@axis)[:,None]*axis;vp=v-(v@axis)[:,None]*axis
        angles=np.degrees(np.arctan2(np.cross(up,vp)@axis,np.sum(up*vp,axis=1)))
        limits=h["range_deg"];tol=float(h.get("max_out_of_plane_deg",5))
        if len(limits)!=2 or not -180<=limits[0]<limits[1]<=180 or not 0<tol<=15:raise ValueError("Invalid authored range/plane tolerance")
        flagged=np.any(held[:,j]|reacquired[:,j],axis=1)|(residual>math.sin(math.radians(tol)))|(angles<limits[0])|(angles>limits[1])
        rows.append({"id":name,"axis":axis.tolist(),"range_deg":limits,"angles_deg":angles.tolist(),"review_required":flagged.tolist(),"flagged_frames":int(flagged.sum()),"max_out_of_plane_deg":float(np.degrees(np.arcsin(np.clip(residual,0,1))).max())})
    if not 1<=len(rows)<=32:raise ValueError("1..32 explicit hinges required")
    data={"format":"SERA_MOTION_HINGE_REFERENCE_RESULT_V1","fps":r["fps"],"coordinate_system":r["coordinate_system"],"filtered_sha256":sha(folder/"filtered.npy"),"mapping_sha256":sha(mapping),"hinges":rows,"quality_approved":False,"status":"reference_only_not_rig_animation"}
    with out.open("x") as f:json.dump(data,f,indent=2,allow_nan=False)
    return data
