"""Candidate planning and benchmark comparisons, without automatic acceptance."""
import argparse
import json
from copy import deepcopy
from pathlib import Path
from quad_authoring import digest, require, VIEWS
from mesh_edit_session import fingerprint

def read(p): return json.loads(Path(p).read_text(encoding="utf-8"))
def write(p,value): 
    with Path(p).open("x",encoding="utf-8") as f: json.dump(value,f,indent=2,ensure_ascii=False)

# Reusable operation templates; selections/dimensions are supplied explicitly.
RECIPES={
    "recessed_panel":[{"op":"inset","scale":.75},{"op":"extrude","scale":1}],
    "raised_panel":[{"op":"inset","scale":.8},{"op":"extrude","scale":1}],
    "planar_main_face":[{"op":"planarize","select":"face"}],
    "support_loop":[{"op":"loop_cut","fraction":.5}],
}
def expand(recipe,parameters):
    require(recipe in RECIPES,"unknown recipe")
    steps=deepcopy(RECIPES[recipe])
    require(len(steps)==len(parameters),"one explicit parameter mapping per operation")
    for step,params in zip(steps,parameters):
        require("op" not in params,"recipe operation cannot be overridden")
        step.update(params)
    return steps

def plan(base,config,out):
    source=read(base); cfg=read(config)
    require(source.get("quad_authoring",{}).get("stage")=="silhouette","standalone silhouette only")
    require(source.get("edit_session",{}).get("format")=="SERA_MESH_EDIT_V2","resume design required")
    cameras=cfg["review_cameras"]
    require(set(cameras)==set(VIEWS) and all({"direction","target","ortho_scale"}<=set(v) for v in cameras.values()),"fixed cameras required for every view")
    require(not source.get("camera_fits"),"camera fit conflicts with fixed comparison")
    variants=cfg["variants"]; require(2<=len(variants)<=12,"2–12 candidate variants")
    out=Path(out);out.mkdir(parents=True,exist_ok=False)
    manifest={"format":"SERA_EDIT_CANDIDATES_V1","base_sha256":digest(base),"camera_sha256":fingerprint(cameras),"candidates":[]}
    for index,variant in enumerate(variants):
        candidate=deepcopy(source); candidate["review_cameras"]=deepcopy(cameras)
        candidate["review_resolution"]=cfg["review_resolution"]
        for name,ops in variant["parts"].items():
            dest=candidate["edit_session"]["parts"][name]["operations"]
            require(not dest,"base checkpoint contains pending operations")
            for op in ops:
                if "recipe" in op: dest.extend(expand(op["recipe"],op["parameters"]))
                else: dest.append(op)
        candidate["name"]=variant["label"]
        file=out/("candidate_%02d.json"%index);write(file,candidate)
        manifest["candidates"].append({"label":variant["label"],"file":file.name,"sha256":digest(file),"status":"unrendered"})
    write(out/"candidate_manifest.json",manifest)

def measured(folder):
    root=Path(folder); e=read(root/"quad_evidence.json")
    require(e.get("geometry_gate")=="passed","geometry gate not passed")
    required={"edit_actual_mesh.json","edit_resume_design.json","projections.json",*(v+".png" for v in VIEWS)}
    require(required<=set(e["files"]),"missing benchmark evidence")
    for name,value in e["files"].items():
        p=Path(name);require(not p.is_absolute() and ".." not in p.parts,"invalid artifact path")
        require(digest(root/p)==value,"artifact mismatch: "+name)
    projections=read(root/"projections.json")
    camera={v:{k:projections[v][k] for k in ("resolution","ortho_scale","camera_rotation","target")} for v in VIEWS}
    mesh=read(root/"edit_actual_mesh.json")["parts"]
    metrics={}
    for name,p in mesh.items():
        f=p["face_metrics"]; edges=p["edge_metrics"]
        metrics[name]={"faces":len(f),"max_plane_residual_m":max(x["plane_residual_m"] for x in f),
                       "max_edge_ratio":max(x["edge_ratio"] for x in f),"min_area_m2":min(x["area_m2"] for x in f),
                       "edges_over_30_deg":sum(x["dihedral_deg"] is not None and x["dihedral_deg"]>30 for x in edges)}
    return {"asset":e["asset_id"],"stage":e["stage"],"camera":camera,"metrics":metrics,"evidence_sha256":digest(root/"quad_evidence.json"),"folder":str(root)}

def compare(folders,out):
    rows=[measured(f) for f in folders]
    require(len(rows)>=2,"at least two rendered candidates")
    base=rows[0]
    require(all((r["asset"],r["stage"],r["camera"])==(base["asset"],base["stage"],base["camera"]) and r["metrics"].keys()==base["metrics"].keys() for r in rows),"comparison scope/cameras mismatch")
    write(out,{"format":"SERA_EDIT_BENCHMARK_V1","candidates":rows,"decision":"pending_visual_review","selected":None,
               "limitations":"Only authored parts compared. Edge counts depend on tessellation. No automatic aesthetic ranking."})

if __name__=="__main__":
    p=argparse.ArgumentParser();sub=p.add_subparsers(dest="command",required=True)
    a=sub.add_parser("plan");a.add_argument("base");a.add_argument("config");a.add_argument("out")
    a=sub.add_parser("compare");a.add_argument("out");a.add_argument("folders",nargs="+")
    args=p.parse_args()
    if args.command=="plan":plan(args.base,args.config,args.out)
    else:compare(args.folders,args.out)
