"""Opt-in offline comparison of five progressively reduced bevel budgets.
All variants are rebuilt independently from the same authored mesh/pivots.
"""
import copy
import json
import bpy

LEVELS = (("P1", .00015), ("P2", .00030), ("P3", .00045),
          ("P4", .00065), ("P5", .00135))
PROTECTED = ("Back_Gap_Shield_", "Spine_", "Guide_", "Slide_Tongue_",
             "Core_Collar_", "Shoulder_Socket_", "Neck_Collar", "Waist_Link")

def generate(spec, out, baseline, build, mesh_report, render_views, mesh_interference):
    root = out / "polygon_series"
    root.mkdir()
    original = {r["name"]: r for r in baseline}
    total = sum(r["triangles"] for r in baseline)
    levels = []
    views = json.loads((out / "projections.json").read_text())
    cameras = {k: {"target": v["target"], "ortho_scale": v["ortho_scale"],
                   "direction": [a-b for a,b in zip(v["camera_location"],v["target"])]}
               for k,v in views.items()}
    for label, cutoff in LEVELS:
        variant = copy.deepcopy(spec)
        changed = []
        for part in variant["parts"]:
            if part["shape"] != "mesh" or part["name"].startswith(PROTECTED):
                continue
            width = float(part.get("bevel", 0))
            if 0 < width <= cutoff + 1e-10:
                part["bevel"] = 0
                changed.append(part["name"])
        dest = root / label.lower()
        dest.mkdir()
        objects = build(variant)
        rows = mesh_report(objects)
        counts = {r["name"]: r for r in rows}
        if set(counts) != set(original):
            raise ValueError("mesh identity changed")
        if any(r["non_manifold_edges"] > original[r["name"]]["non_manifold_edges"]
               or r["zero_area_faces"] > original[r["name"]]["zero_area_faces"]
               or (abs(original[r["name"]]["signed_volume"]) > 1e-12 and
                   r["signed_volume"] * original[r["name"]]["signed_volume"] <= 0)
               for r in rows):
            raise ValueError("topology regression in " + label)
        count = sum(r["triangles"] for r in rows)
        # Do not disguise a non-reducing candidate as a successful stage.
        previous = levels[-1]["triangles"] if levels else total
        if count >= previous:
            raise ValueError("not strictly decreasing: " + label)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "model.blend"))
        bpy.ops.export_scene.gltf(filepath=str(dest / "model.glb"),
            export_format="GLB", use_selection=True, export_yup=True,
            export_animations=False, export_extras=True)
        (dest / "mesh_report.json").write_text(json.dumps(rows, indent=2))
        interference = mesh_interference(objects, spec.get("intentional_overlaps", []))
        (dest / "interference.json").write_text(json.dumps(interference, indent=2))
        render_views(objects, dest, int(spec.get("review_resolution", 768)),
            spec.get("landmarks", {}), cameras,
            {}, {}, selected_views=["front","back","left","back_3q"])
        levels.append({"level": label, "cutoff_metres": cutoff,
            "changed_meshes": changed, "triangles": count,
            "reduction_percent": round(100*(total-count)/total,2),
            "rest_pose_interference_candidates": interference.get("unreviewed_count"),
            "model": label.lower()+"/model.glb"})
    result = {"format":"SERA_POLYGON_SERIES_V1", "baseline_triangles": total,
        "levels":levels, "protected_prefixes":list(PROTECTED),
        "limits":"Independent authored geometry variants; rest-pose reports only. Full articulation, outline, UV, visual and Android performance approval pending."}
    (root / "comparison.json").write_text(json.dumps(result, indent=2))
