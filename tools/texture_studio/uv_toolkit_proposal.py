"""UV Toolkit packing candidate for canonical face-corner data; no UV approval.
Upstream packer runs separately from Blender UI, with explicit independent validation.
"""
import argparse,copy,hashlib,importlib.util,json,math
from pathlib import Path
from types import SimpleNamespace
import numpy as np
from shapely.geometry import box
from shapely.strtree import STRtree
from uv_improvement import metrics

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p,d):
    with p.open("x",encoding="utf-8") as f:json.dump(d,f,ensure_ascii=False,indent=2,allow_nan=False)
def repack(handoff,layout_path,packer_path,out):
    gp=handoff/"face_geometry.json";hp=handoff/"handoff.json"
    before={str(p):sha(p) for p in (gp,hp,layout_path,packer_path)}
    g=json.loads(gp.read_text());h=json.loads(hp.read_text());base=json.loads(layout_path.read_text())
    if g["format"]!="SERA_PF_FACE_GEOMETRY_V4" or h["format"]!="SERA_PF_TEXTURE_HANDOFF_V4" or h["face_geometry_sha256"]!=sha(gp) or h["geometry_sha256"]!=g["geometry_sha256"]:
        raise ValueError("Stale handoff")
    baseline=metrics(g,base)
    # Reviewed fixed upstream source; execute only in isolated production environment.
    import sys
    spec=importlib.util.spec_from_file_location("sera_reviewed_uvtk_packer",packer_path)
    mod=importlib.util.module_from_spec(spec);sys.modules[spec.name]=mod;spec.loader.exec_module(mod)
    class CheckedPacker(mod.MaxRectsPacker):
        """Retain upstream BSSF scoring/order, correct free rectangle bookkeeping."""
        def __init__(self,**kw):
            super().__init__(**kw);self.placed=[]
        def _split_free_rect(self,free_rect,placed):
            # Upstream caller removes the chosen rect after this hook. Split
            # every intersecting free rectangle, not only the chosen one.
            updated=[free_rect]
            for r in self.free_rects:
                if r is free_rect:
                    updated.extend(self._split_free_rect_result(r,placed))
                elif r.intersects(placed):
                    updated.extend(self._split_free_rect_result(r,placed))
                else:updated.append(r)
            self.free_rects=updated;self.placed.append(placed)
        def _prune_contained(self):
            unique={}
            for r in self.free_rects:
                if r.w>1e-12 and r.h>1e-12:
                    unique.setdefault((r.x,r.y,r.w,r.h),r)
            self.free_rects=list(unique.values())
            super()._prune_contained()

    groups={}
    for f in g["faces"]:
        r=base["faces"][str(f["id"])]
        groups.setdefault((f["part"],r["chart"]),[]).append(str(f["id"]))
    # Existing charts may not span distinct author parts.
    if len(groups)!=len({key[1] for key in groups}):raise ValueError("Cross-part chart")
    if len(groups)>500:raise ValueError("Bounded packer: at most 500 charts")
    keys=sorted(groups)
    arrays=[np.concatenate([np.asarray(base["faces"][fid]["uv"],float) for fid in groups[k]]) for k in keys]
    out.mkdir(parents=True,exist_ok=False)
    rows=[];eligible=[]
    # Undo upstream position-only normalization using actual placed rectangles.
    # Never accept its origin fallback for an unplaced island.
    for i,scale in enumerate((1.0,.8,.6,.4,.25,.15)):
        row={"id":i+1,"uniform_scale":scale,"status":"rejected"}
        try:
            mins=[a.min(axis=0) for a in arrays]
            dims=[(a.max(axis=0)-m)*scale for a,m in zip(arrays,mins)]
            margin=4/1024
            islands=[SimpleNamespace(bbox=(0,0,float(d[0]),float(d[1]))) for d in dims]
            packer=CheckedPacker(margin=margin)
            positions=packer.pack(islands,rotate_step=90)
            if len(positions)!=len(keys) or len(packer.placed)!=len(keys):raise ValueError("Incomplete placement")
            extent=max(max(r.x2,r.y2) for r in packer.placed)
            positions=[(x*extent,y*extent,rot) for x,y,rot in positions]
            p=copy.deepcopy(base)
            p.update(format="SERA_PF_UVTK_PROPOSAL_V1",method="UV_TOOLKIT_PROPOSAL",review="pending",quality_approved=False)
            p["resolution"]=[1024,1024]
            rectangles=[]
            for k,m,d,(x,y,rot) in zip(keys,mins,dims,positions):
                if rot not in (0,90,180,270):raise ValueError("Unexpected rotation")
                t=math.radians(rot);mat=np.array([[math.cos(t),-math.sin(t)],[math.sin(t),math.cos(t)]])
                corners=np.array([[0,0],[d[0],0],d,[0,d[1]]])@mat.T
                low=corners.min(axis=0);high=corners.max(axis=0)
                pos=np.array([x+margin,y+margin])
                rbox=box(*pos,*(pos+high-low))
                if not box(margin-1e-9,margin-1e-9,1-margin+1e-9,1-margin+1e-9).covers(rbox):
                    raise ValueError("Island outside padded atlas")
                rectangles.append(rbox)
                for fid in groups[k]:
                    a=np.asarray(base["faces"][fid]["uv"],float)
                    p["faces"][fid]["uv"]=(((a-m)*scale)@mat.T-low+pos).tolist()
                    p["faces"][fid]["reason"]="UV Toolkit pack candidate; manual review required"
            tree=STRtree(rectangles)
            for j,r in enumerate(rectangles):
                for q in tree.query(r.buffer(8/1024-1e-8)):
                    if q>j and r.distance(rectangles[int(q)])<8/1024-1e-8:raise ValueError("Packing fallback overlap or insufficient rectangle gap")
            m=metrics(g,p)
            row["metrics"]=m
            if m["overlap_pairs"] or m["chart_gap_px_capped32"]<7.99:raise ValueError("UV overlap or measured gap <8px")
            if m["stretch_p95"]>baseline["stretch_p95"]+1e-4 or m["density_ratio_p95_p05"]>baseline["density_ratio_p95_p05"]+1e-4:raise ValueError("Stretch or relative density worsened")
            path=out/f"candidate_{i+1}.json";write(path,p)
            row.update(status="numeric_candidate_pending_visual",sha256=sha(path))
            eligible.append((row,path))
        except Exception as e:row["reason"]=type(e).__name__+": "+str(e)
        rows.append(row)
    if before!={str(p):sha(p) for p in (gp,hp,layout_path,packer_path)}:raise RuntimeError("Inputs changed")
    selected=max(eligible,key=lambda x:x[0]["metrics"]["occupancy"]) if eligible else None
    report={"format":"SERA_UVTK_COMPARISON_V1","packer_adapter":"all_intersecting_free_rects_and_raw_placement_extent","inputs_sha256":before,"baseline":baseline,"attempts":rows,
            "parts":len({k[0] for k in keys}),"charts":len(keys),"selected_id":selected[0]["id"] if selected else None,
            "quality_approved":False,"status":"numeric_candidate_pending_visual" if selected else "no_valid_candidate",
            "limits":["Repacking only; no new chart cuts or automatic manual UV approval","8px gap/4px outer margin provisional; mip and rendered appearance separate","Density absolute scale and occupancy may decrease; not a claim of improvement"]}
    write(out/"comparison.json",report)
    if selected is None:raise ValueError("No valid pack candidate")
    return report

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("handoff","layout","packer","output"):p.add_argument(name,type=Path)
    a=p.parse_args();print(json.dumps(repack(a.handoff,a.layout,a.packer,a.output)))
