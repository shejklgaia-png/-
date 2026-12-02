"""V5.4: approved blueprint -> explicit quad edit session -> actual Blender geometry.

No image synthesis or automatic aesthetic approval. The approval is a recorded
external decision, not an authenticated signature. Geometry uses world metres.
"""
import argparse
import json
import math
import os
import shutil
from copy import deepcopy
from pathlib import Path

from mesh_edit_session import fingerprint, validate
from quad_authoring import require
from production_gate import sha, safe

FORMAT = "SERA_BLUEPRINT_LOCK_V1"
GEOMETRY = "SERA_BLUEPRINT_GEOMETRY_V1"
EPS = 1e-6
VIEWS = [(math.cos(i*math.pi/4), math.sin(i*math.pi/4), 0)
         for i in range(8)] + [(0,0,1),(0,0,-1)]

def read(path):
    return json.loads(path.read_text(encoding="utf-8"))

def write(path, data):
    with path.open("x", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2, allow_nan=False)

def state_part(name, part):
    s = validate(deepcopy(part["state"]))
    ids = list(s["vertices"])
    return {"name": name, "shape": "mesh", "material": part["material"],
            "vertices": list(s["vertices"].values()),
            "faces": [[ids.index(v) for v in face] for face in s["faces"].values()]}

def contract(lock):
    g, a = lock["geometry"], lock["approval"]
    require(lock["format"] == FORMAT and g["format"] == GEOMETRY, "blueprint format")
    require(g["units"] == "m" and g["axes"] == "Blender_X_right_Y_back_Z_up", "common world axes required")
    require(isinstance(g["parts"], dict) and bool(g["parts"]), "blueprint parts")
    require(bool(g["asset_id"]) and bool(g["revision"]), "blueprint revision identity")
    if lock.get("mode") == "private_candidate":
        require(os.environ.get("SERA_PRIVATE_BLUEPRINT_CANDIDATE") == "1", "private candidate runner only")
        require(a["decision"]=="pending" and not a["reviewer"] and not a["reference"],"candidate must remain unapproved")
        require(not a["edits"] and not a["new_parts"] and a["envelope_tolerance_m"]==0,"candidate geometry must remain frozen")
    else:
        require(lock.get("mode") is None,"unknown blueprint mode")
        require(a["decision"] == "accepted" and a["reviewer"] and a["reference"], "recorded external shape approval required")
    require(a["geometry_sha256"] == fingerprint(g), "approval/geometry mismatch")
    require(a["asset_id"] == g["asset_id"] and a["revision"] == g["revision"], "approval revision mismatch")
    require(g["observations"] and "inferences" in g, "observations and hidden geometry assumptions required")
    for name, p in g["parts"].items():
        require(isinstance(name, str) and name and p["material"], "part identity/material")
        validate(p["state"])
    from blueprint_hierarchy import plan
    plan(g)
    if g.get("hierarchy") is not None:
        require(not a["new_parts"],"hierarchy inventory additions require a new approved revision")
    require(set(a["edits"]) <= g["parts"].keys(), "unknown edit target")
    require(len(set(a["new_parts"])) == len(a["new_parts"]) and not set(a["new_parts"]) & g["parts"].keys(), "new part contract")
    for name, edit in a["edits"].items():
        s = g["parts"][name]["state"]
        require(set(edit.get("vertices", [])) <= s["vertices"].keys(), "unknown editable vertex")
        require(set(edit.get("faces", [])) <= s["faces"].keys(), "unknown editable face")
        require(type(edit.get("topology", False)) is bool, "topology flag")
    tolerance = a["envelope_tolerance_m"]
    require(type(tolerance) in (float,int) and math.isfinite(tolerance) and 0 <= tolerance <= .005, "envelope tolerance 0..5mm")
    required = {"source", "traces", "comparison", "multiview", "geometry"}
    require(required <= set(a["evidence"]), "approved source/trace/comparison/ten-view/geometry evidence required")
    for row in a["evidence"].values():
        digest = row["sha256"]
        require(len(digest) == 64 and all(c in "0123456789abcdef" for c in digest), "evidence digest")
    return g, a

def check_evidence(lock, root):
    _, a = contract(lock)
    for item in a["evidence"].values():
        path = safe(root, item["path"])
        require(path.is_file() and sha(path) == item["sha256"], "changed/missing blueprint evidence: "+item["path"])
    require(fingerprint(read(safe(root, a["evidence"]["geometry"]["path"]))) == fingerprint(lock["geometry"]), "geometry file/embedded mismatch")

def explicit(spec):
    require(not any(k in spec for k in ("surface_authoring","mechanism_graph","hard_surface","design_shell")), "V5.4 uses explicit meshes, not implicit generators")
    parts = {p["name"]: p for p in spec["parts"]}
    require(len(parts) == len(spec["parts"]), "duplicate part")
    for p in parts.values():
        require(p["shape"] == "mesh" and not any(k in p for k in
                ("parent","location","rotation_deg","cuts","bevel","cleanup_distance","vertex_edits")),
                "explicit common-world mesh only: "+p["name"])
    return parts

def prepare(geometry_path, approval_path, template_path, output_path, candidate=False):
    g, a = read(geometry_path), read(approval_path)
    lock = {"format": FORMAT, "geometry": g, "approval": a}
    if candidate: lock["mode"]="private_candidate"
    check_evidence(lock, approval_path.parent)
    require(output_path.parent.resolve() == approval_path.parent.resolve(), "output must share the approval evidence directory")
    spec = read(template_path)
    if candidate:
        require(set(spec)<= {"format","name","materials","parts","design_intent","review_resolution","motion_sweeps"},"candidate template fields restricted")
        require(spec.get("format")=="SERA_MODELING_STUDIO_V1","candidate template format")
    require(not spec.get("parts") and not spec.get("edit_session"), "empty explicit template required")
    spec["blueprint_lock"] = lock
    spec["parts"] = [state_part(n,p) for n,p in g["parts"].items()]
    spec["quad_authoring"] = {"format":"SERA_QUAD_AUTHORING_V1","asset_id":g["asset_id"],
                              "stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"}
    spec["edit_session"] = {"format":"SERA_MESH_EDIT_V2","parts":{
        n:{"state":p["state"],"base_sha256":fingerprint(p["state"]),"operations":[]}
        for n,p in g["parts"].items()}}
    if g.get("hierarchy") is not None:
        spec["motion_sweeps"] = deepcopy(g["hierarchy"].get("motion_sweeps",[]))
    explicit(spec)
    write(output_path, spec)

def bounds(points, direction):
    x,y,z = direction
    axes = [(-y,x,0),(0,0,1)] if z == 0 else [(1,0,0),(0,1,0)]
    out=[]
    for axis in axes:
        values=[sum(a*b for a,b in zip(p,axis)) for p in points]
        out.extend((min(values),max(values)))
    return out

def point(states, ref):
    name, ident = ref
    return states[name]["vertices"][ident]

def inspect(lock, states, parts):
    g,a = contract(lock)
    baseline = {n:p["state"] for n,p in g["parts"].items()}
    require(set(states)==set(parts) and set(baseline)<=states.keys(), "all baseline and candidate parts need stable edit IDs")
    require(set(states)-set(baseline)<=set(a["new_parts"]), "unapproved added part")
    failures=[]; measurements={}
    for n, old in baseline.items():
        new=states[n]; edit=a["edits"].get(n,{})
        allowed_v=set(edit.get("vertices",[])); allowed_f=set(edit.get("faces",[]))
        if parts[n]["material"] != g["parts"][n]["material"]:
            failures.append(n+": material changed")
        if not edit.get("topology",False) and (set(old["vertices"]) != set(new["vertices"]) or set(old["faces"]) != set(new["faces"])):
            failures.append(n+": topology changed")
        for k,p in old["vertices"].items():
            if k not in allowed_v and (k not in new["vertices"] or math.dist(p,new["vertices"][k])>EPS):
                failures.append(n+":"+k+" protected vertex moved or removed")
        for k,f in old["faces"].items():
            if k not in allowed_f and new["faces"].get(k)!=f:
                failures.append(n+":"+k+" protected face changed")
        oldp=list(old["vertices"].values()); newp=list(new["vertices"].values())
        delta=[max(abs(x-y) for x,y in zip(bounds(oldp,d),bounds(newp,d))) for d in VIEWS]
        measurements[n]={"ten_view_bounds_drift_m":delta}
        if max(delta)>a["envelope_tolerance_m"]+EPS:
            failures.append(n+": approved projected envelope changed")
    oldp=[p for s in baseline.values() for p in s["vertices"].values()]
    newp=[p for s in states.values() for p in s["vertices"].values()]
    global_delta=[max(abs(x-y) for x,y in zip(bounds(oldp,d),bounds(newp,d))) for d in VIEWS]
    if max(global_delta)>a["envelope_tolerance_m"]+EPS:
        failures.append("assembly projected envelope changed")
    links=[]
    for link in g.get("connections",[]):
        p,q=link["a"],link["b"]
        # Preserve relative offset, not only distance: useful for seam and joint anchors.
        op,oq=point(baseline,p),point(baseline,q)
        np,nq=point(states,p),point(states,q)
        drift=math.dist([b-c for b,c in zip(oq,op)],[b-c for b,c in zip(nq,np)])
        tol=link["tolerance_m"]
        require(type(tol) in (float,int) and math.isfinite(tol) and 0<=tol<=.005,"connection tolerance")
        links.append({"a":p,"b":q,"offset_drift_m":drift,"tolerance_m":tol})
        if drift>tol+EPS: failures.append("connection drift: "+str((p,q)))
    thickness=[]
    for item in g.get("thickness",[]):
        d=math.dist(point(states,item["a"]),point(states,item["b"]))
        low=item["minimum_m"]
        require(type(low) in (float,int) and math.isfinite(low) and low>0,"positive thickness target")
        thickness.append({"a":item["a"],"b":item["b"],"distance_m":d,"minimum_m":low})
        if d+EPS<low: failures.append("thickness anchor below minimum")
    return {"format":FORMAT,"asset_id":g["asset_id"],"revision":g["revision"],
            "geometry_sha256":fingerprint(g),"approval_sha256":fingerprint(a),
            "passed":not failures,"failures":failures,"parts":measurements,
            "assembly_ten_view_bounds_drift_m":global_delta,"connections":links,"thickness":thickness,
            "shape_approval":a["decision"],"mode":lock.get("mode","approved"),
            "visual_approval":"pending","motion_approval":"pending",
            "limits":"Projected extrema and declared anchor pairs, not pixel silhouette IoU, full shell thickness or swept collision. No automatic aesthetic approval."}

def preflight(spec, source, out):
    lock=spec.get("blueprint_lock")
    if lock is None: return
    explicit(spec)
    if lock.get("mode")=="private_candidate":
        require(spec["quad_authoring"]["stage"]=="silhouette","candidate cannot advance stage")
    require(spec.get("quad_authoring",{}).get("asset_id")==lock["geometry"]["asset_id"],"blueprint asset mismatch")
    # Resume files retain the same relative evidence paths under blueprint_inputs.
    root=source.parent / "blueprint_inputs" if source.name=="edit_resume_design.json" else source.parent
    check_evidence(lock,root)
    if lock["geometry"].get("hierarchy") is not None:
        require(spec.get("motion_sweeps",[])==lock["geometry"]["hierarchy"].get("motion_sweeps",[]),"unapproved motion sweep changes")
    target=out/"blueprint_inputs"
    target.mkdir()
    for row in lock["approval"]["evidence"].values():
        path=safe(root,row["path"]); dest=safe(target,row["path"])
        dest.parent.mkdir(parents=True,exist_ok=True)
        if dest.exists():
            require(sha(dest)==row["sha256"],"duplicate evidence path conflict")
        else:
            shutil.copyfile(path,dest)
        require(sha(dest)==row["sha256"],"copied evidence mismatch")

def verify_design(spec, states, out):
    lock=spec.get("blueprint_lock")
    if lock is None: return None
    require(states is not None,"blueprint needs edit session")
    parts=explicit(spec)
    report=inspect(lock,states,parts)
    write(out/"blueprint_lock_source.json",lock)
    write(out/"blueprint_lock_design.json",report)
    require(report["passed"],"blueprint design rejected: "+str(report["failures"]))
    return report

def verify_actual(spec, states, objects, binding, out):
    lock=spec.get("blueprint_lock")
    if lock is None: return
    require(binding is not None,"blueprint needs actual mesh ID binding")
    parts=explicit(spec)
    actual={}
    for obj in objects:
        name=obj.name
        require(name in states and name not in actual,"unexpected Blender object")
        s=deepcopy(states[name])
        mapping=binding[name]["vertices"]
        s["vertices"]={mapping[v.index]:list(obj.matrix_world @ v.co) for v in obj.data.vertices}
        require(set(s["vertices"])==set(states[name]["vertices"]),"actual vertex mapping incomplete")
        # bind() proves actual face identity; reconstruct actual winding as well.
        fm=binding[name]["faces"]
        for face in obj.data.polygons:
            key=fm[face.index]
            q=[mapping[i] for i in face.vertices]
            expected=states[name]["faces"][key]
            require(any(q==expected[i:]+expected[:i] for i in range(4)),"actual winding changed")
            s["faces"][key]=expected
        actual[name]=s
    report=inspect(lock,actual,parts)
    write(out/"blueprint_lock_actual.json",report)
    require(report["passed"],"actual blueprint rejected: "+str(report["failures"]))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("command",choices=["prepare"])
    for name in ("geometry","approval","template","output"): p.add_argument(name,type=Path)
    a=p.parse_args()
    prepare(a.geometry,a.approval,a.template,a.output)

if __name__=="__main__": main()
