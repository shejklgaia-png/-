"""Convert measured production diagnostics into a bounded review queue, never approval."""
import json
from pathlib import Path

def assess(kind,metrics):
    findings=[]
    def add(code,severity,action,evidence):
        findings.append({"code":code,"severity":severity,"action":action,"evidence":evidence})
    if kind=="model":
        rows=metrics["primitives"]
        for r in rows:
            if r["degenerate_triangles"] or not r["finite_normals"]:
                add("mesh_defect","repair_required","Locate primitive in Blender original; preserve quads and compare actual renders",r)
        add("mesh_review","visual_required","Inspect silhouette, planes, interference and original quad topology in current native renderer",{"triangles":metrics["triangles"]})
    elif kind=="motion":
        rows=metrics["rotation_tracks"]
        if not rows:add("no_rotation_tracks","unmeasured","Inspect actual rig/clip binding",{})
        for r in rows:
            if r.get("status"):add("unsupported_track","unmeasured","Inspect native interpolation",r)
            elif r["norm_error_max"]>1e-5:add("quaternion_norm","repair_required","Normalize source quaternion track, compare retarget and contact",r)
        add("motion_review","visual_required","Inspect knee axis, thigh twist, planted contact and transitions; angular speed alone does not prove jitter",{})
    elif kind=="texture":
        add("texture_review","visual_required","Inspect edge map with authored material masks, seams and actual render; do not maximize Canny pixel count",metrics)
    elif kind=="uv":
        add("uv_review","visual_required","Compare selected numerical candidate with manual face layout; correct seams and padding before existing validation",metrics)
    return {"kind":kind,"findings":findings,"quality_approved":False,
            "status":"repair_or_review_required","automatic_source_edit":False}
