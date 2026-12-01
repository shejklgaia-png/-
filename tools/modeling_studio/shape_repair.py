"""Compile explicit review corrections into guarded, unapproved Modesta candidates.

No free-text geometry guessing; the reviewer selects IDs and dimensions.
Only standalone silhouette-stage checkpoints are supported by the current
mesh edit and shell compilers. Never mutate the source artifact.
"""
import argparse
from copy import deepcopy
import json
import math
from pathlib import Path

from shape_hierarchy_review import checked_evidence, assess, digest, load, nonempty
from mesh_edit_session import fingerprint, selected, edges, apply, validate
from constrained_edit import transaction
from design_shell import grammar, sheet, gap

FORMAT = "SERA_SHAPE_REPAIR_V1"
VIEWS = ("front", "back", "left", "right", "top", "bottom", "front_3q", "back_3q")
MESH_RECIPES = ("move_vertices", "move_ridge", "flatten_face", "scale_section")
SHELL_RECIPES = ("ridge_height", "rail_position", "fold_angle")


def require(ok, message):
    if not ok:
        raise ValueError("shape_repair: " + message)


def write(path, data):
    with Path(path).open("x", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2, allow_nan=False)


def number(value, low, high):
    require(type(value) in (int, float) and math.isfinite(value)
            and low <= value <= high, "numeric value outside allowed range")
    return value


def vector(value):
    require(isinstance(value, list) and len(value) == 3, "XYZ list required")
    return [number(x, -10, 10) for x in value]


def sealed(root, evidence, name):
    require(name in evidence["files"], "missing sealed " + name)
    path = root / name
    require(digest(path) == evidence["files"][name], "changed " + name)
    return load(path)


def context(review_path):
    review_path = Path(review_path).resolve()
    review = load(review_path)
    ep = (review_path.parent / review["evidence"]).resolve()
    e, _ = checked_evidence(ep)
    assessment = assess(review, ep)
    require(e["stage"] == "silhouette", "current edit compilers support silhouette only; restart earlier stage explicitly")
    require(review.get("decision") == "rejected" and nonempty(review.get("reviewer")),
            "explicit rejected visual review required")
    require(not assessment["accepted_for_next_stage"] and assessment["rework"],
            "no rejected visual finding")
    root = ep.parent
    base = sealed(root, e, "edit_resume_design.json")
    actual = sealed(root, e, "edit_actual_mesh.json")["parts"]
    checkpoint = sealed(root, e, "edit_checkpoint.json")
    require(base.get("quad_authoring", {}).get("asset_id") == e["asset_id"]
            and base["quad_authoring"]["stage"] == e["stage"]
            and base["quad_authoring"].get("shape_hierarchy") == e["shape_hierarchy"],
            "resume design does not match review")
    require(base.get("edit_session", {}).get("parts") == checkpoint["parts"],
            "resume differs from sealed checkpoint")
    require(not any(k in base for k in ("parts_factory", "mechanism_graph", "surface_authoring",
                                        "hard_surface", "design_shell")),
            "standalone research checkpoint only")
    shell = "design_shell_source.json" in e["files"]
    if shell:
        source = sealed(root, e, "design_shell_source.json")
        report = sealed(root, e, "design_shell_report.json")
        require(sealed(root, e, "design_shell_actual.json").get("passed") is True
                and report["source_sha256"] == fingerprint(source), "shell evidence mismatch")
    else:
        source = report = None
    jobs = base["edit_session"]["parts"]
    for name, job in jobs.items():
        require(not job.get("operations") and fingerprint(job["state"]) == job["base_sha256"]
                and actual[name]["state_sha256"] == job["base_sha256"], "stale ID checkpoint")
    findings = {}
    for row in review["parts"]:
        for key, item in row["criteria"].items():
            if item["status"] != "rejected":
                continue
            require(nonempty(item.get("observation")) and nonempty(item.get("requested_change"))
                    and isinstance(item.get("preserve"), list) and item["preserve"]
                    and all(nonempty(x) for x in item["preserve"]), "incomplete rejected finding")
            renders = row.get("render_files", [])
            allowed = {v + ".png" for v in VIEWS} | {"clay/" + v + ".png" for v in VIEWS}
            require(isinstance(renders, list) and all(isinstance(n, str) for n in renders)
                    and set(renders) <= allowed and set(renders) <= set(e["files"])
                    and len({Path(n).stem for n in renders}) >= 2
                    and any(Path(n).stem in ("front_3q", "back_3q") for n in renders)
                    and any(n.startswith("clay/") for n in renders),
                    "rejected finding needs sealed views including oblique and clay")
            findings[(row["part"], key)] = {
                "observation": item["observation"], "requested_change": item["requested_change"],
                "preserve": item["preserve"], "render_files": renders}
    require(bool(findings), "no actionable findings")
    return review_path, ep, e, base, actual, findings, source, report


def packet(review_path):
    rp, ep, e, base, actual, findings, source, report = context(review_path)
    jobs = base["edit_session"]["parts"]
    rows = []
    for (part, criterion), finding in findings.items():
        row = {"part": part, "criterion": criterion, **finding, "operations": []}
        if part in jobs:
            state = jobs[part]["state"]
            row["targets"] = {"vertices_local_m": state["vertices"], "faces": state["faces"],
                              "edges": sorted(edges(state["faces"])),
                              "face_metrics": actual[part]["face_metrics"],
                              "edge_metrics": actual[part]["edge_metrics"]}
            row["targets"]["visible_image_maps"] = [
                {"view": v, "image": v+".png", "map": "edit_views/"+v+"_visible.json"}
                for v in VIEWS if "edit_views/"+v+"_visible.json" in e["files"]]
            row["fixed_vertices"] = []
            row["max_displacement_m"] = None
            if source is not None:
                row["targets"]["shell"] = report["parts"][part]
                row["allowed_recipes"] = list(SHELL_RECIPES)
            else:
                row["allowed_recipes"] = list(MESH_RECIPES)
                row["fixed_edges"] = []
        else:
            row["allowed_recipes"] = []
            row["blocked"] = "no editable ID checkpoint; redesign explicitly"
        rows.append(row)
    return {"format": FORMAT, "asset_id": e["asset_id"], "stage": e["stage"],
            "review_sha256": digest(rp), "evidence_sha256": digest(ep),
            "mode": "shell" if source is not None else "mesh",
            "findings": rows, "shell_source": source,
            "limits": "Reviewer must explicitly select coordinates and dimensions. No automatic approval."}


def mesh_operations(state, recipes):
    ops = []
    touched = set()
    for row in recipes:
        kind = row["recipe"]
        require(kind in MESH_RECIPES, "unknown mesh recipe")
        if kind in ("move_vertices", "move_ridge"):
            op = {"op": "move", "select": "vertex" if kind == "move_vertices" else "edge",
                  "ids": row["ids"], "delta": vector(row["delta_m"])}
            require(math.hypot(*op["delta"]) > 0, "zero displacement")
            touched.update(selected(state, op))
            ops.append(op)
        elif kind == "flatten_face":
            op = {"op": "planarize", "select": "face", "ids": row["ids"],
                  "origin": vector(row["origin_m"]), "normal": vector(row["normal"])}
            require(math.hypot(*op["normal"]) > 1e-12, "zero normal")
            touched.update(selected(state, op))
            ops.append(op)
        else:
            # Scale selected cross-section vertices along one local coordinate.
            axis = row["axis"]
            require(type(axis) is int and 0 <= axis < 3, "invalid local axis")
            center = number(row["center_m"], -10, 10)
            scale = number(row["scale"], .5, 1.5)
            ids = selected(state, {"select": "vertex", "ids": row["ids"]})
            require(scale != 1 and len(ids) >= 2, "section needs distinct scale and two vertices")
            # Use the current candidate coordinates so successive edits compose.
            current = deepcopy(state)
            for op in ops:
                apply(current, op)
            for v in ids:
                delta = [0., 0., 0.]
                delta[axis] = (current["vertices"][v][axis] - center) * (scale - 1)
                if delta[axis] != 0:
                    ops.append({"op": "move", "select": "vertex", "ids": [v], "delta": delta})
            touched.update(ids)
    require(ops and touched, "no coordinate operations")
    return ops, touched


def mesh_candidate(base, rows):
    candidate = deepcopy(base)
    jobs = candidate["edit_session"]["parts"]
    by_part = {}
    for row in rows:
        by_part.setdefault(row["part"], []).append(row)
    receipts = {}
    for part, group in by_part.items():
        job = jobs[part]
        state = job["state"]
        # One explicit preservation budget per finding; use the strictest.
        locked, locked_edges, budgets, recipes = set(), set(), [], []
        for row in group:
            fixed = row["fixed_vertices"]
            fixed_edges = row["fixed_edges"]
            require(isinstance(fixed, list) and set(fixed) <= state["vertices"].keys()
                    and isinstance(fixed_edges, list) and set(fixed_edges) <= edges(state["faces"]).keys(),
                    "unknown preservation IDs")
            require(fixed or fixed_edges, "explicit fixed attachment/outline vertices or edges required")
            locked.update(fixed)
            locked_edges.update(fixed_edges)
            budgets.append(number(row["max_displacement_m"], .000001, .1))
            recipes.extend(row["operations"])
        ops, touched = mesh_operations(state, recipes)
        locked.update(v for edge_id in locked_edges for v in edge_id.split(":"))
        require(not touched & locked, "correction overlaps preserved geometry")
        cfg = {"format": "SERA_CONSTRAINED_EDIT_V1",
               "movable_vertices": sorted(touched), "fixed_vertices": sorted(locked),
               "fixed_edges": sorted(locked_edges), "max_total_displacement_m": min(budgets),
               "max_solver_adjustment_m": min(.004, min(budgets)), "tolerance_m": .0001}
        solved, receipt = transaction(state, ops, cfg, apply, validate, fingerprint)
        require(receipt["decision"] == "committed", "constraint rollback: " + receipt.get("reason", ""))
        require(fingerprint(solved) != fingerprint(state), "correction has no resulting change")
        job["operations"], job["constraints"] = ops, cfg
        receipts[part] = receipt
    return candidate, receipts


def shell_candidate(base, source, rows):
    cfg = deepcopy(source)
    sheets = deepcopy(cfg["sheets"] if "sheets" in cfg else grammar(cfg["grammar"], cfg["parameters"]))
    originals = {s["name"]: deepcopy(s) for s in sheets}
    targets = {s["name"]: s for s in sheets}
    touched = set()
    for row in rows:
        panel = targets[row["part"]]
        touched.add(row["part"])
        for op in row["operations"]:
            kind = op["recipe"]
            require(kind in SHELL_RECIPES, "unknown shell recipe")
            if kind == "fold_angle":
                rail = op["band"]
                require(isinstance(rail, list) and len(rail) == 2, "band needs two adjacent rails")
                pairs = list(zip(panel["rails"], panel["rails"][1:]))
                i = pairs.index(tuple(rail))
                panel["band_angles_deg"][i] = number(op["angle_deg"], -75, 75)
            else:
                i = op["section"]
                require(type(i) is int and 0 <= i < len(panel["sections"]), "invalid section")
                section = panel["sections"][i]
                if kind == "ridge_height":
                    section["ridge_z"] = number(op["value_m"], -10, 10)
                else:
                    j = panel["rails"].index(op["rail"])
                    section["x"][j] = number(op["value_m"], -10, 10)
    reports = {}
    for name, panel in targets.items():
        before = originals[name]
        old_v, old_f, _ = sheet(before)
        v, f, report = sheet(panel)
        require(old_f == f and len(old_v) == len(v), "topology change unsupported")
        require(all(a[0] >= b[0]-1e-9 and a[1] <= b[1]+1e-9
                    for a, b in zip(report["bounds_m"], cfg["envelope_m"])), "shell outside envelope")
        if name in touched:
            group = [r for r in rows if r["part"] == name]
            # Explicit local-vertex locks and displacement budget refer to sealed V4 IDs.
            locked = set()
            for row in group:
                fixed = row["fixed_vertices"]
                require(isinstance(fixed, list) and fixed
                        and all(isinstance(k, str) and k in {"V"+str(i) for i in range(len(v))} for k in fixed),
                        "shell needs explicit fixed vertex IDs")
                locked.update(int(k[1:]) for k in fixed)
            require(all(math.dist(old_v[i], v[i]) <= 1e-9 for i in locked),
                    "shell correction moves fixed vertex")
            budget = min(number(r["max_displacement_m"], .000001, .1) for r in group)
            maximum = max(math.dist(a,b) for a,b in zip(old_v,v))
            require(0 < maximum <= budget, "shell unchanged or displacement budget exceeded")
        reports[name] = report
    names = list(reports)
    for i, a in enumerate(names):
        for b in names[i+1:]:
            require(gap(reports[a]["bounds_m"], reports[b]["bounds_m"]) >= cfg.get("min_clearance_m", .001),
                    "shell clearance cannot be certified")
    cfg.pop("grammar", None)
    cfg.pop("parameters", None)
    cfg["sheets"] = sheets
    candidate = deepcopy(base)
    candidate["parts"] = []
    candidate.pop("edit_session")
    candidate["design_shell"] = cfg
    return candidate, reports


def plan(review_path, config_path, out):
    rp, ep, e, base, actual, findings, source, report = context(review_path)
    cfg = load(config_path)
    require(cfg.get("format") == FORMAT and cfg.get("asset_id") == e["asset_id"]
            and cfg.get("stage") == e["stage"] and cfg.get("review_sha256") == digest(rp)
            and cfg.get("evidence_sha256") == digest(ep)
            and cfg.get("mode") == ("shell" if source is not None else "mesh"), "stale correction packet")
    rows = cfg["findings"]
    require(isinstance(rows, list) and rows, "no correction findings")
    keys = [(r["part"], r["criterion"]) for r in rows]
    require(len(keys) == len(set(keys)) and set(keys) <= set(findings), "unknown or duplicate findings")
    for row in rows:
        require(row["part"] in base["edit_session"]["parts"], "part not editable")
        require(isinstance(row.get("operations"), list) and row["operations"], "explicit operations required")
    cameras = base.get("review_cameras", {})
    require(set(cameras) == set(VIEWS) and all({"direction","target","ortho_scale"} <= set(v) for v in cameras.values())
            and not base.get("camera_fits"), "fixed original camera contract required")
    require(type(base.get("review_resolution")) is int, "explicit original resolution required")
    candidate, receipts = (shell_candidate(base, source, rows) if source is not None
                           else mesh_candidate(base, rows))
    candidate["name"] = base.get("name", e["asset_id"]) + " — review repair candidate"
    out = Path(out)
    out.mkdir(parents=True, exist_ok=False)
    write(out / "candidate.json", candidate)
    write(out / "repair_manifest.json", {
        "format": "SERA_SHAPE_REPAIR_RESULT_V1", "asset_id": e["asset_id"],
        "stage": e["stage"], "review_sha256": digest(rp), "evidence_sha256": digest(ep),
        "config_sha256": digest(config_path), "candidate_sha256": digest(out / "candidate.json"),
        "addressed": [{"part": p, "criterion": c, **findings[(p,c)]} for p,c in keys],
        "unaddressed": [{"part": p, "criterion": c} for p,c in findings if (p,c) not in keys],
        "operations": [{"part": row["part"], "criterion": row["criterion"],
                        "operations": row["operations"], "fixed_vertices": row["fixed_vertices"],
                        "fixed_edges": row.get("fixed_edges", []),
                        "max_displacement_m": row["max_displacement_m"]} for row in rows],
        "preflight": receipts, "status": "unrendered", "visual_review": "pending",
        "limits": "Preflight is not actual Blender evidence. Rebuild with normal production gates and re-review."})


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)
    a = sub.add_parser("packet")
    a.add_argument("review")
    a.add_argument("out")
    a = sub.add_parser("plan")
    a.add_argument("review")
    a.add_argument("config")
    a.add_argument("out")
    args = p.parse_args()
    if args.command == "packet":
        write(args.out, packet(args.review))
    else:
        plan(args.review, args.config, args.out)


if __name__ == "__main__":
    main()
