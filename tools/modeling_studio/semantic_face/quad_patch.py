"""SFM -> existing SWM closed all-quad compiler, with stable logical face IDs."""
from face_graph import require
import numpy as np
from semantic_surface import compile_parts
from collections import Counter

def build(doc,swm,coords,solution,mapping):
    spec,lineage,report=compile_parts(swm,coords)
    parts={p["name"]:p for p in spec["parts"]};labels={}
    for patch in swm["patches"]:
        name=patch["id"];p=parts[name]
        # SWM preserves outer face order, followed by inner and sidewalls.
        subdivide=any(len(r["vertices"])!=4 for r in patch["faces"])
        tags=[]
        for r in patch["faces"]:
            fid=mapping[name+"/"+r["id"]];tags.extend([fid]*(len(r["vertices"]) if subdivide else 1))
        outer_count=len(tags)
        if patch["mode"]=="shell":tags+=["@inner"]*outer_count+["@wall"]*(len(p["faces"])-2*outer_count)
        require(len(tags)==len(p["faces"]),"face lineage mismatch")
        # Check logical outer plane against every emitted vertex, not just authored corners.
        for f,tag in zip(p["faces"],tags):
            require(len(f)==4,"nonquad")
            if tag.startswith("@"):continue
            plane=solution["planes"][tag];v=np.asarray([p["vertices"][i] for i in f])
            require(float(np.max(np.abs(v@plane["normal"]-plane["offset_m"])))<=1e-7,"quad left logical plane")
            n=np.cross(v[1]-v[0],v[2]-v[0]);ln=np.linalg.norm(n)
            require(ln>1e-12 and float(n@plane["normal"])/ln>.999,"face normal conflicts with authored plane")
        p["preserve_authored_winding"]=True
        p["face_materials"]=[p["material"] if tag.startswith("@") else doc["faces"][tag]["material"] for tag in tags]
        p["sfm_face_ids"]=tags
        labels[name]=tags
    return spec,labels,lineage,report

def actual_parts(spec,labels,actual):
    from scipy.spatial import cKDTree
    require(actual["format"]=="SERA_SWM_ACTUAL_MESH_V1","actual capture format")
    expect={p["name"]:p for p in spec["parts"]}
    require(len(actual["parts"])==len(expect) and {p["name"] for p in actual["parts"]}==set(expect),"actual parts mismatch")
    out=[];actual_labels={}
    def canonical(f):return min(tuple(f[i:]+f[:i]) for i in range(len(f)))
    for p in actual["parts"]:
        q=expect[p["name"]];v=np.asarray(p["vertices"],float);ref=np.asarray(q["vertices"],float)
        require(v.shape==ref.shape and np.isfinite(v).all(),"actual vertices")
        distances,idx=cKDTree(ref).query(v)
        require(max(distances)<=1e-6 and len(set(idx.tolist()))==len(ref),"actual vertex mismatch")
        look={canonical(f):tag for f,tag in zip(q["faces"],labels[p["name"]])}
        keys=[canonical([int(idx[i]) for i in f]) for f in p["faces"]]
        require(Counter(keys)==Counter(canonical(f) for f in q["faces"]),"actual face topology/winding mismatch")
        material_lookup={canonical(f):m for f,m in zip(q["faces"],q["face_materials"])}
        require(p.get("face_materials")==[material_lookup[k] for k in keys],"actual face material mismatch")
        actual_labels[p["name"]]=[look[k] for k in keys]
        require(p.get("sfm_face_ids")==actual_labels[p["name"]],"actual face ID mismatch")
        out.append(p)
    return out,actual_labels
