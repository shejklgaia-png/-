"""CPU semantic face authoring atop SWM. Never overwrite source files."""
import argparse
from pathlib import Path
from face_graph import load,extract,match,write,read,sha,source_file,require
from plane_solver import solve
from quad_patch import build,actual_parts
from face_projection import review
def main():
    p=argparse.ArgumentParser(description=__doc__);s=p.add_subparsers(dest="command",required=True)
    for name in ("extract","match","solve","compile","review","cad","gmsh","libigl"):
        c=s.add_parser(name);c.add_argument("source",type=Path);c.add_argument("output",type=Path)
        if name=="extract":c.add_argument("--step",type=int,default=24)
        if name=="review":c.add_argument("--actual",type=Path,required=True);c.add_argument("--blend",type=Path,required=True)
        if name in ("compile","review"):c.add_argument("--candidate",action="store_true",help="Render diagnostic candidate; never mark failed gate passed")
        if name=="libigl":c.add_argument("--iterations",type=int,default=50);c.add_argument("--threshold",type=float,default=1e-5)
        if name=="gmsh":c.add_argument("--face",required=True);c.add_argument("--divisions",type=int,default=4)
    a=p.parse_args()
    if a.command=="extract":extract(a.source,a.output,a.step);return
    if a.command=="libigl":
        from oss_adapters import libigl_candidate
        libigl_candidate(a.source,a.output,a.iterations,a.threshold);return
    doc,swm,members,mapping,records,adjacency=load(a.source)
    if a.command=="match":write(a.output,match(doc,swm,records));return
    coords,solution=solve(doc,swm,members)
    if a.command=="solve":write(a.output,{"coordinates":coords,"solution":solution,"adjacency":adjacency});return
    spec,labels,lineage,report=build(doc,swm,coords,solution,mapping)
    if a.command in ("cad","gmsh"):
        from oss_adapters import export_step,gmsh_patch
        if a.command=="cad":export_step(spec,a.output)
        else:gmsh_patch(doc,swm,coords,a.face,a.divisions,a.output)
        return
    parts=spec["parts"]
    if a.command=="review":
        actual=read(a.actual);require(sha(a.blend)==actual["blend_sha256"],"BLEND SHA mismatch")
        parts,labels=actual_parts(spec,labels,actual)
    a.output.mkdir(parents=True,exist_ok=False)
    result=review(doc,swm,records,parts,labels,a.source.parent,a.output)
    result.update({"project_sha256":sha(a.source),"stage":"actual_blend" if a.command=="review" else "design","solution":solution,"adjacency":adjacency,"face_labels":labels,"lineage":lineage,"surface_report":report})
    if a.command=="review":result["blend_sha256"]=sha(a.blend)
    result["diagnostic_candidate"]=bool(a.candidate)
    result["production_approved"]=False
    write(a.output/"sfm_report.json",result)
    if a.candidate:
        # Diagnostic only; the protected projection result is never changed.
        if a.command=="compile":
            spec["name"]+=" UNAPPROVED CANDIDATE"
            write(a.output/"candidate_spec.json",spec)
        return
    require(result["passed"],"protected face or silhouette mismatch; inspect review images")
    if a.command=="compile":write(a.output/"modeling_spec.json",spec)
if __name__=="__main__":main()
