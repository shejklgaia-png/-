"""Create structurally distinct shell studies and evidence-bound review packets."""
import argparse
import json
import math
from pathlib import Path
from copy import deepcopy
from design_shell import GRAMMARS, grammar, sheet
from mesh_edit_session import fingerprint
from quad_authoring import require, digest, VIEWS

RUBRIC={"silhouette":25,"plane_composition":20,"mechanical_structure":15,
        "whole_body_fit":15,"functional_plausibility":10,"detail_balance":10,"game_readability":5}

def read(p): return json.loads(Path(p).read_text(encoding="utf-8"))
def write(p,d):
    with Path(p).open("x",encoding="utf-8") as f: json.dump(d,f,indent=2,ensure_ascii=False)

def plan(base,out):
    source=read(base); cfg=source["design_shell"]
    require(cfg.get("format")=="SERA_DESIGN_SHELL_V4" and "grammar" in cfg,"grammar design required")
    require(set(source["review_cameras"])==set(VIEWS) and all({"target","direction","ortho_scale"}<=set(c) for c in source["review_cameras"].values()),"fixed review cameras required")
    out=Path(out);out.mkdir(parents=True,exist_ok=False)
    manifest={"format":"SERA_SHELL_EXPLORATION_V1","source_sha256":digest(base),
              "cameras_sha256":fingerprint(source["review_cameras"]),"candidates":[]}
    signatures=set()
    for kind in GRAMMARS:
        s=deepcopy(source);s["design_shell"]["grammar"]=kind;s["name"]=source["name"]+" / "+kind
        parts=grammar(kind,cfg["parameters"])
        # Precompute only geometry signatures and structural diversity; actual
        # rendered results are collected separately.
        signature=[]
        for p in parts:
            v,f,r=sheet(p)
            signature.append({"bands":len(p["band_angles_deg"]),"openings":len(r["opening_cells"]),
                              "vertices":len(v),"quads":len(f),"angle_profile":p["band_angles_deg"]})
        key=fingerprint(signature)
        require(key not in signatures,"duplicate structural candidate")
        signatures.add(key)
        path=out/(kind+".json");write(path,s)
        manifest["candidates"].append({"grammar":kind,"design":path.name,"sha256":digest(path),
                                       "structure":signature,"status":"unrendered"})
    write(out/"manifest.json",manifest)

def collect(folder):
    root=Path(folder); e=read(root/"quad_evidence.json")
    require(e["geometry_gate"]=="passed","geometry not passed")
    needed={"design_shell_source.json","design_shell_report.json","design_shell_actual.json","model.blend","model.glb",
            "projections.json",*(v+".png" for v in VIEWS)}
    require(needed<=e["files"].keys(),"missing actual shell evidence")
    for name,h in e["files"].items():
        p=Path(name);require(not p.is_absolute() and ".." not in p.parts,"invalid evidence path")
        require(digest(root/p)==h,"changed evidence "+name)
    actual=read(root/"design_shell_actual.json");report=read(root/"design_shell_report.json")
    src=read(root/"design_shell_source.json")
    require(actual["passed"] and report["source_sha256"]==fingerprint(src),"shell evidence mismatch")
    cams=read(root/"projections.json")
    # Camera distance may differ for orthographic renders; target, rotation and
    # scale must match within measured floating-point noise; retain raw angles.
    views={k:{"target":v["target"],"rotation":v["camera_rotation"],
              "scale":v["ortho_scale"],"resolution":v["resolution"]} for k,v in cams.items()}
    return {"grammar":report["grammar"],"asset":e["asset_id"],"stage":e["stage"],
            "purpose":report["purpose"],"envelope":report["envelope_m"],"cameras":views,
            "parts":actual["parts"],"clearance":actual["clearance"],
            "evidence_sha256":digest(root/"quad_evidence.json"),"folder":str(root),
            "source_parameters":src.get("parameters"),"review":None}

def compare(folders,out):
    rows=[collect(f) for f in folders]
    require(len(rows)>=2 and len({r["grammar"] for r in rows})==len(rows),"distinct rendered grammars required")
    base=rows[0]
    keys=("asset","stage","purpose","envelope","source_parameters")
    def same_camera(a,b):
        if set(a)!=set(b): return False
        for k in a:
            x,y=a[k],b[k]
            if x["resolution"]!=y["resolution"]: return False
            if not math.isclose(x["scale"],y["scale"],rel_tol=0,abs_tol=1e-7): return False
            for key,tol in (("target",1e-7),("rotation",2e-6)):
                if len(x[key])!=len(y[key]) or not all(math.isclose(i,j,rel_tol=0,abs_tol=tol) for i,j in zip(x[key],y[key])): return False
        return True
    for r in rows:
        require(all(r[k]==base[k] for k in keys),"comparison conditions differ: "+r["grammar"])
        require(same_camera(r["cameras"],base["cameras"]),"comparison camera conditions differ: "+r["grammar"])
    write(out,{"format":"SERA_SHELL_REVIEW_V1","rubric":RUBRIC,"candidates":rows,
               "decision":"pending_visual_review","selected":None,
               "note":"Whole-body fit and game readability require actual corresponding evidence. Missing ratings are not zero and no automatic selection."})

def review(packet,decisions,out):
    p=read(packet);d=read(decisions)
    require(p["format"]=="SERA_SHELL_REVIEW_V1","invalid review packet")
    require(d["packet_sha256"]==digest(packet),"review packet hash mismatch")
    require(isinstance(d["reviewer"],str) and d["reviewer"].strip(),"reviewer required")
    entries=d["reviews"];require(set(entries)=={r["grammar"] for r in p["candidates"]},"all candidates need explicit review")
    for r in p["candidates"]:
        actual=collect(r["folder"])
        require(actual["evidence_sha256"]==r["evidence_sha256"],"review evidence changed")
        q=entries[r["grammar"]]
        require(q["evidence_sha256"]==r["evidence_sha256"],"rating evidence mismatch")
        require(q["decision"] in ("reject","defer","candidate"),"invalid judgment")
        require(isinstance(q["observation"],str) and q["observation"].strip(),"observation required")
        scores=q["scores"];require(set(scores)==set(RUBRIC),"all rubric fields required")
        require(all(x is None or (type(x) in (int,float) and math.isfinite(x) and 0<=x<=5) for x in scores.values()),"scores 0..5 or null")
        q["weighted_score"]=sum(scores[k]*w/5 for k,w in RUBRIC.items()) if all(x is not None for x in scores.values()) else None
        r["review"]=q
    p["reviewer"]=d["reviewer"];p["decision"]="review_recorded_no_auto_adoption"
    write(out,p)

if __name__=="__main__":
    p=argparse.ArgumentParser();s=p.add_subparsers(dest="cmd",required=True)
    a=s.add_parser("plan");a.add_argument("base");a.add_argument("out")
    a=s.add_parser("compare");a.add_argument("out");a.add_argument("folders",nargs="+")
    a=s.add_parser("review");a.add_argument("packet");a.add_argument("decisions");a.add_argument("out")
    args=p.parse_args()
    if args.cmd=="plan":plan(args.base,args.out)
    elif args.cmd=="compare":compare(args.folders,args.out)
    else:review(args.packet,args.decisions,args.out)
