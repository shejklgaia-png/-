"""Private, per-feature reference and actual-geometry receipt.

This gate distinguishes candidate production from formal readiness. It checks
evidence binding, coverage and declared measurements, not aesthetic truth.
"""
import hashlib, json, math, os, subprocess, sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import knowledge_bridge as kb
import shape_knowledge_v2 as v2
import final_shape_surface as surf

KINDS=("detail","curved_surface","bevel")
PLAN="SERA_SHAPE_PLAN_V1"
RECEIPT="SERA_SHAPE_APPLICATION_V1"
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def read(path):return json.loads(Path(path).read_text(encoding="utf-8"))
def write(path,data):kb.write(path,data)
def require(ok,reason):
    if not ok:raise ValueError(reason)
def nonempty(value):return isinstance(value,str) and bool(value.strip())
def number(value):return type(value) in (int,float) and math.isfinite(value)
def units(plan):
    require(isinstance(plan,dict) and plan.get("format") in (PLAN,v2.PLAN),"shape plan format required")
    newer=plan["format"]==v2.PLAN
    us=plan.get("units")
    require(isinstance(us,list) and bool(us),"shape units missing")
    result={}
    coverage={}
    for u in us:
        uid=u.get("id")
        require(nonempty(uid) and uid not in result,"unique unit ID required")
        targets=u.get("targets")
        require(isinstance(targets,list) and bool(targets) and all(nonempty(t) for t in targets) and len(set(targets))==len(targets),uid+": targets")
        kind=u.get("kind"); status=u.get("status")
        require(kind in KINDS and status in ("adopt","unresolved","not_applicable"),uid+": kind/status")
        require(nonempty(u.get("location")) and nonempty(u.get("reason")),uid+": location/reason")
        refs=u.get("references",[])
        require(isinstance(refs,list),uid+": references")
        for ref in refs:
            require(nonempty(ref.get("id")) and type(ref.get("observation")) is int and ref["observation"]>=0 and ref.get("decision") in ("adopt","reject") and nonempty(ref.get("reason")),uid+": invalid reference")
        if status=="adopt":
            require(any(r["decision"]=="adopt" for r in refs) and nonempty(u.get("design")),uid+": adopted reference and design required")
            measures=u.get("measurements",[])
            require(isinstance(measures,list) and bool(measures),uid+": measurement selectors missing")
            require(set(m.get("object") for m in measures)==set(targets),uid+": every target needs measurement")
            ids=set()
            for m in measures:
                mid=m.get("id"); typ=m.get("kind"); vertex=m.get("vertices")
                require(nonempty(mid) and mid not in ids and (typ in ("distance","angle","circumradius") or newer and typ in surf.EXT),uid+": measurement ID/kind")
                if newer:
                    v2.check_landmarks(uid,m)
                else:
                    require(isinstance(vertex,list) and len(vertex)==(2 if typ=="distance" else 3) and len(set(vertex))==len(vertex) and all(type(v) is int and v>=0 for v in vertex),uid+": vertex selector")
                require(number(m.get("target")) and number(m.get("tolerance")) and m["tolerance"]>=0,uid+": target and tolerance")
                require((m["target"]>=0 if typ=="face_normal_angle" else m["target"]>0) and (typ not in ("angle","face_normal_angle") or m["target"]<=180),uid+": target out of range")
                ids.add(mid)
        elif status=="unresolved":
            require(nonempty(u.get("search_scope")) and nonempty(u.get("alternative")),uid+": unresolved search/alternative")
        else:
            require(not refs,uid+": not_applicable cannot claim reference adoption")
        for target in targets:coverage.setdefault(target,set()).add(kind)
        result[uid]=u
    if newer:
        v2.check_plan(plan,result,coverage)
    return result,coverage

def preflight(spec,out,packet,*,source_dir=None):
    p=spec.get("shape_knowledge_plan")
    if p is None:
        data={"format":RECEIPT,"status":"pending","reason":"no shape_knowledge_plan; candidate only"}
    else:
        us,_=units(p)
        wanted={r["id"] for u in us.values() for r in u.get("references",[])}
        try:
            records=kb.shape_records(packet.get("commit"),wanted) if wanted else {}
            for uid,u in us.items():
                for ref in u.get("references",[]):
                    row=records[ref["id"]]["record"]
                    require(ref["observation"]<len(row["observations"]),uid+": observation not found")
                    if ref["decision"]=="adopt":
                        facet=u["kind"]
                        require(bool(row["facets"].get(facet)),uid+": selected feature does not cover "+facet)
                        require(row["observations"][ref["observation"]].get("value") is not None,uid+": unknown observation cannot be adopted")
            data={"format":RECEIPT,"status":"planned","knowledge_commit":packet.get("commit"),
                  "snapshot_sha256":sha(Path(out)/"knowledge_snapshot.json"),"plan":p,"sources":records}
            if p["format"]==v2.PLAN:
                require(source_dir is not None,"V2 design source directory required")
                data["expected_final_outputs"]=["model.glb"]+(["model_grouped.glb"] if spec.get("grouped_export") else [])+(["model_lod.glb"] if spec.get("lod") else [])
                data["plan_definition_sha256"]=v2.fingerprint(p)
                data["exemption_evidence"]=v2.check_exemptions(us,source_dir)
                if "shape_knowledge_bindings" in spec:
                    data["bindings"]=read(v2.evidence_path(source_dir,spec["shape_knowledge_bindings"]))
        except (ValueError,RuntimeError,OSError,KeyError,subprocess.SubprocessError) as exc:
            data={"format":RECEIPT,"status":"pending","reason":str(exc)}
    write(Path(out)/"shape_plan_receipt.json",data)
    if os.environ.get("SERA_SHAPE_KNOWLEDGE_REQUIRED")=="1" and data["status"]!="planned":
        raise ValueError("required shape reference preflight failed: "+data.get("reason",""))
    return data

def geometry_evidence(out,objects,plan_receipt):
    """Measure declared local source-vertex selectors on the actual Blender mesh.
    V2 local source samples are intermediate until every final GLB is reread.
    """
    meshes={o.name:o for o in objects if o.type=="MESH"}
    result={"format":RECEIPT,"status":"pending","plan_sha256":sha(Path(out)/"shape_plan_receipt.json"),
            "parts":sorted(meshes),"measurements":{},"blockers":[]}
    if plan_receipt["status"]!="planned":
        result["blockers"].append("no resolved reference plan")
    else:
        plan=plan_receipt["plan"]
        us,cov=units(plan)
        newer=plan["format"]==v2.PLAN
        bound={}
        if newer:
            try:
                require(len(meshes)==sum(o.type=="MESH" for o in objects),"duplicate actual mesh names")
                result["mesh_sha256"]=v2.mesh_descriptor(meshes)
                result["vertex_counts"]={name:len(obj.data.vertices) for name,obj in meshes.items()}
                result["plan_definition_sha256"]=v2.fingerprint(plan)
                v2.check_exemption_receipt(us,plan_receipt.get("exemption_evidence"))
                bound=v2.check_bindings(plan_receipt.get("bindings"),
                    result["plan_definition_sha256"],result["mesh_sha256"],us)
            except (ValueError,KeyError,TypeError) as exc:
                result["blockers"].append(str(exc))
        for target in sorted(meshes):
            if cov.get(target,set())!=set(KINDS):
                result["blockers"].append(target+": detail/curve/bevel coverage incomplete")
        for target in sorted(meshes):
            if not newer and not any(u["kind"]=="detail" and u["status"]=="adopt" and target in u["targets"] for u in us.values()):
                result["blockers"].append(target+": no adopted detail reference")
        for target in sorted(set(cov)-set(meshes)):
            result["blockers"].append(target+": actual mesh missing")
        for uid,u in us.items():
            if u["status"]=="unresolved":
                result["blockers"].append(uid+": unresolved reference")
            if u["status"]!="adopt" or (newer and uid not in bound):continue
            actual=[]
            for m in u["measurements"]:
                try:
                    obj=meshes[m["object"]]
                    vertices=bound[uid][m["id"]]["vertices"] if newer else m["vertices"]
                    if newer and any(i>=len(obj.data.vertices) for i in vertices):
                        result["blockers"].append(uid+"/"+m["id"]+": vertex index out of range")
                        continue
                    extras={}
                    pts=[obj.data.vertices[i].co.copy() for i in vertices]
                    typ=m["kind"]
                    if newer and typ in surf.EXT:
                        obj.data.calc_loop_triangles()
                        value,unit,extras=surf.metric(dict(m,vertices=vertices),[tuple(v.co) for v in obj.data.vertices],[tuple(t.vertices) for t in obj.data.loop_triangles])
                        if typ=="section_fit_radius":require(extras["rms_m"]<=m["max_rms"],"source arc residual limit")
                    elif typ=="distance":
                        value=(pts[0]-pts[1]).length; unit="m"
                    else:
                        a=pts[0]-pts[1];b=pts[2]-pts[1]
                        require(a.length>1e-10 and b.length>1e-10,"coincident vertices")
                        if typ=="angle":value=math.degrees(a.angle(b));unit="deg"
                        else:
                            cross=a.cross(b).length
                            require(cross>1e-12,"collinear circumradius selector")
                            value=a.length*b.length*(pts[0]-pts[2]).length/(2*cross);unit="m"
                    require(number(value),"nonfinite measurement")
                    passing=abs(value-m["target"])<=m["tolerance"]
                    actual.append(dict(m,vertices=vertices,value=value,unit=unit,passed=passing,coordinate_system="Blender object local; m / deg; no GLB index equivalence"))
                    if extras:actual[-1]["details"]=extras
                    if not passing:result["blockers"].append(uid+"/"+m["id"]+": tolerance exceeded")
                except (KeyError,IndexError,ValueError) as exc:
                    result["blockers"].append(uid+"/"+m["id"]+": "+str(exc))
            result["measurements"][uid]=actual
    result["status"]=("source_measured" if plan_receipt.get("plan",{}).get("format")==v2.PLAN else "measured") if not result["blockers"] else "pending"
    write(Path(out)/"shape_measurements.json",result)
    return result

def check_final_artifacts(out, receipt, blender):
    if receipt.get("plan",{}).get("format")!=v2.PLAN:return
    root=Path(out); measured=read(root/"shape_measurements.json")
    # No bindings on first pass: remain candidate rather than inventing selectors.
    if measured.get("status")!="source_measured":
        surf.dump(root/"shape_final_outputs.json",{"status":"pending","blocker":"unresolved source evidence"})
        return
    subprocess.run([blender,"-b","--factory-startup","--disable-autoexec","-t","1",str(root/"model.blend"),"--python-exit-code","1","--python",str(Path(surf.__file__).resolve()),"--",str(root.resolve())],check=True)
    ev=read(root/"shape_final_outputs.json")
    if ev.get("status")!="measured":
        measured["status"]="pending";measured["blockers"].append("post-export: "+ev.get("blocker","verification incomplete"))
    else:
        us,_=units(receipt["plan"]);bound=v2.check_bindings(receipt.get("bindings"),measured["plan_definition_sha256"],measured["mesh_sha256"],us)
        surf.check_output(root,receipt["plan"],bound,measured)
        measured["status"]="measured"
    write(root/"shape_measurements.json",measured)

def finish(out):
    out=Path(out); p=read(out/"shape_plan_receipt.json"); m=read(out/"shape_measurements.json")
    review={"format":RECEIPT,"model_sha256":sha(out/"model.glb"),"blend_sha256":sha(out/"model.blend"),
            "plan_sha256":sha(out/"shape_plan_receipt.json"),"measurements_sha256":sha(out/"shape_measurements.json"),
            "reviewer":"","units":{}}
    if p["status"]=="planned":
        review["units"]={u["id"]:{"status":"pending","observation":"","images":{}} for u in p["plan"]["units"]}
    write(out/"shape_application_review.json",review)

def assess(root,part_names):
    """Require actual build records and per-unit visual dispositions, not just IDs."""
    root=Path(root)
    try:
        p=read(root/"shape_plan_receipt.json");m=read(root/"shape_measurements.json");v=read(root/"shape_application_review.json")
        require(p.get("status")=="planned" and m.get("status")=="measured" and not m.get("blockers"),"shape plan/measurements incomplete")
        require(p["snapshot_sha256"]==sha(root/"knowledge_snapshot.json"),"snapshot mismatch")
        e=read(root/"knowledge_evidence.json")
        require(e.get("snapshot_sha256")==p["snapshot_sha256"],"knowledge evidence snapshot mismatch")
        for name in ("shape_plan_receipt.json","shape_measurements.json","model.glb"):
            require(e.get("evidence",{}).get(name)==sha(root/name),"knowledge evidence mismatch: "+name)
        require(p["knowledge_commit"]==read(root/"knowledge_snapshot.json").get("commit"),"knowledge revision mismatch")
        require(m["plan_sha256"]==sha(root/"shape_plan_receipt.json"),"measurement plan mismatch")
        require(v.get("format")==RECEIPT and v["model_sha256"]==sha(root/"model.glb") and v["blend_sha256"]==sha(root/"model.blend"),"review model mismatch")
        require(v["plan_sha256"]==sha(root/"shape_plan_receipt.json") and v["measurements_sha256"]==sha(root/"shape_measurements.json"),"review receipt mismatch")
        us,cov=units(p["plan"])
        require(set(m["parts"])==set(part_names)==set(cov) and all(k==set(KINDS) for k in cov.values()),"actual part coverage mismatch")
        require(set(v["units"])==set(us) and nonempty(v.get("reviewer")),"unit review missing")
        if p["plan"]["format"]==v2.PLAN:
            require(p.get("plan_definition_sha256")==m.get("plan_definition_sha256")==v2.fingerprint(p["plan"]),
                    "V2 plan definition mismatch")
            v2.check_exemption_receipt(us,p.get("exemption_evidence"))
            signatures,counts=m["mesh_sha256"],m["vertex_counts"]
            require(set(signatures)==set(counts)==set(part_names) and all(
                    v2.is_digest(signatures[k]) and type(counts[k]) is int and counts[k]>0 for k in part_names),
                    "V2 actual mesh signature/vertex inventory mismatch")
            bound=v2.check_bindings(p.get("bindings"),m["plan_definition_sha256"],signatures,us)
            v2.check_measurement_records(us,m["measurements"],bound,counts)
            require(e.get("evidence",{}).get("shape_final_outputs.json")==sha(root/"shape_final_outputs.json"),"final artifact evidence mismatch")
            surf.check_output(root,p["plan"],bound,m)
        else:
            for target in part_names:
                require(any(u["kind"]=="detail" and u["status"]=="adopt" and target in u["targets"] for u in us.values()),target+": no adopted detail reference")
        for uid,u in us.items():
            require(u["status"]!="unresolved",uid+": unresolved")
            if u["status"]=="adopt":
                require(len(m["measurements"].get(uid,[]))==len(u["measurements"]) and all(x.get("passed") is True for x in m["measurements"][uid]),uid+": measurement missing/failed")
            rv=v["units"][uid]
            require(rv.get("status")=="accepted" and nonempty(rv.get("observation")) and rv.get("images"),uid+": actual visual review missing")
            for relative,digest in rv["images"].items():
                target=(root/relative).resolve()
                require(target.is_relative_to(root.resolve()) and target.suffix.lower()==".png" and target.is_file() and sha(target)==digest,uid+": invalid image evidence")
        return []
    except (ValueError,KeyError,TypeError,OSError,IndexError,OverflowError,surf.struct.error) as exc:
        return ["shape knowledge: "+str(exc)]
