"""Explicit visual review of staged Modesta work. No automatic art approval."""
import argparse
import hashlib
import json
from pathlib import Path

POLICY = "SERA_SHAPE_HIERARCHY_V1"
REVIEW = "SERA_SHAPE_HIERARCHY_REVIEW_V1"
# Retain the existing production stage order: frame before outer armor.
CRITERIA = {
    "silhouette": ("L1", ("silhouette", "proportion", "negative_space")),
    "volume": ("L1", ("volume", "depth", "negative_space")),
    "planes": ("L2", ("primary_planes", "section_profile", "feature_edges")),
    "frame": ("L3", ("mechanism", "joint_axes", "support_path")),
    "armor": ("L2/L3", ("primary_planes", "shell_thickness", "panel_relationship",
                         "functional_clearance")),
    "detail": ("L4", ("detail_hierarchy", "mechanical_purpose",
                      "small_screen_readability")),
}
REWORK = {"silhouette": "silhouette", "volume": "volume", "planes": "planes",
          "frame": "frame", "armor": "planes", "detail": "planes"}
VIEWS = ("front", "back", "left", "right", "top", "bottom", "front_3q", "back_3q")
TECH_REPORTS = ("quad_geometry.json", "interference.json", "motion_review.json")
OPTIONAL_REPORTS = ("joint_hierarchy_review.json", "attachment_review.json",
                    "edit_constraints_actual.json", "surface_authoring_report.json")


def digest(path):
    with Path(path).open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def nonempty(value):
    return isinstance(value, str) and bool(value.strip())


def require(ok, reason):
    if not ok:
        raise ValueError("shape_hierarchy: " + reason)


def checked_evidence(path):
    path = Path(path).resolve()
    e = load(path)
    require(e.get("format") == "SERA_QUAD_EVIDENCE_V1", "wrong evidence format")
    require(e.get("shape_hierarchy") == POLICY, "hierarchy evidence required")
    require(e.get("stage") in CRITERIA and nonempty(e.get("asset_id")), "invalid stage or asset")
    require(e.get("geometry_gate") == "passed", "quad gate not passed")
    files = e.get("files", {})
    required = set(TECH_REPORTS) | {"model.blend", "model.glb", "mesh_report.json",
                                  "projections.json"}
    required |= {v + ".png" for v in VIEWS}
    required |= {"clay/" + v + ".png" for v in VIEWS}
    require(required <= set(files), "missing technical reports or actual renders")
    for name, sha in files.items():
        rel = Path(name)
        target = (path.parent / rel).resolve()
        require(not rel.is_absolute() and ".." not in rel.parts
                and target.is_relative_to(path.parent), "invalid evidence path")
        require(target.is_file() and digest(target) == sha, "changed evidence: " + name)
    geometry = load(path.parent / "quad_geometry.json")
    require(geometry.get("passed") is True, "quad report not passed")
    rows = geometry.get("parts", [])
    names = [row["part"] for row in rows]
    require(bool(names) and len(names) == len(set(names))
            and all(row.get("passed") is True for row in rows), "invalid quad parts")
    return e, names


def template(evidence_path):
    path = Path(evidence_path)
    e, parts = checked_evidence(path)
    layer, criteria = CRITERIA[e["stage"]]
    return {
        "format": REVIEW, "asset_id": e["asset_id"], "stage": e["stage"],
        "layer": layer, "decision": "pending", "reviewer": None,
        "observation": "", "correction_history": "",
        "evidence": path.name, "evidence_sha256": digest(path),
        "technical_review": {
            "status": "pending", "reviewer": None, "observation": "",
            "report_files": [n for n in (*TECH_REPORTS, *OPTIONAL_REPORTS) if n in e["files"]],
        },
        "parts": [{
            "part": part, "render_files": [],
            "criteria": {key: {"status": "pending", "observation": "",
                              "requested_change": "", "preserve": []} for key in criteria},
        } for part in parts],
        "unverified": [],
        "suggested_rework_stage": REWORK[e["stage"]],
        "limits": ("Explicit reviewer statements, not automatic perception or proof of "
                   "independent review. Geometry pass is not clearance or aesthetic approval. "
                   "Record screen-size assessment honestly; Blender is not Android runtime."),
    }


def assess(review, evidence_path):
    e, names = checked_evidence(evidence_path)
    layer, criteria = CRITERIA[e["stage"]]
    require(review.get("format") == REVIEW and review.get("asset_id") == e["asset_id"]
            and review.get("stage") == e["stage"] and review.get("layer") == layer,
            "review does not match artifact stage")
    require(review.get("evidence_sha256") == digest(evidence_path), "evidence hash mismatch")
    blockers = []
    if review.get("decision") != "accepted_for_next_stage":
        blockers.append("explicit decision pending or rejected")
    for k in ("reviewer", "observation", "correction_history"):
        if not nonempty(review.get(k)):
            blockers.append("missing review " + k)
    t = review.get("technical_review", {})
    if t.get("status") != "accepted" or not all(nonempty(t.get(k))
                                                for k in ("reviewer", "observation")):
        blockers.append("technical review pending or rejected")
    reports = t.get("report_files", [])
    if not isinstance(reports, list) or not all(isinstance(n, str) for n in reports):
        blockers.append("invalid technical report list")
    else:
        expected = set(TECH_REPORTS) | {n for n in OPTIONAL_REPORTS if n in e["files"]}
        if not expected <= set(reports) or not set(reports) <= set(e["files"]):
            blockers.append("technical report references incomplete or unsealed")
    rows = review.get("parts", [])
    require(isinstance(rows, list) and all(isinstance(row, dict) for row in rows),
            "invalid parts review")
    ids = [row.get("part") for row in rows]
    require(all(isinstance(n, str) for n in ids) and len(ids) == len(set(ids))
            and set(ids) == set(names), "review must cover every artifact mesh part exactly once")
    allowed = {v + ".png" for v in VIEWS} | {"clay/" + v + ".png" for v in VIEWS}
    rework = []
    for row in rows:
        part = row["part"]
        renders = row.get("render_files", [])
        if not isinstance(renders, list) or not all(isinstance(n, str) for n in renders):
            blockers.append(part + ": invalid render list")
            renders = []
        directions = {Path(n).stem for n in renders if n in allowed}
        if (not set(renders) <= allowed or not set(renders) <= set(e["files"])
                or len(directions) < 2 or not directions.intersection({"front_3q", "back_3q"})
                or not any(n.startswith("clay/") for n in renders)):
            blockers.append(part + ": review needs at least two directions including oblique and clay")
        judgments = row.get("criteria", {})
        require(isinstance(judgments, dict) and set(judgments) == set(criteria),
                part + ": criteria mismatch")
        for key in criteria:
            item = judgments[key]
            require(isinstance(item, dict) and item.get("status") in
                    ("pending", "accepted", "rejected"), part + ": invalid criterion status")
            if item["status"] != "accepted" or not nonempty(item.get("observation")):
                blockers.append(part + ": " + key + " not accepted with observation")
            if item["status"] == "rejected":
                if not nonempty(item.get("requested_change")):
                    blockers.append(part + ": " + key + " missing correction")
                keep = item.get("preserve", [])
                if not isinstance(keep, list) or not keep or not all(nonempty(k) for k in keep):
                    blockers.append(part + ": " + key + " missing preservation constraints")
                rework.append({"part": part, "criterion": key,
                               "stage": REWORK[e["stage"]],
                               "requested_change": item.get("requested_change", ""),
                               "preserve": keep})
    return {"format": "SERA_SHAPE_HIERARCHY_ASSESSMENT_V1", "asset_id": e["asset_id"],
            "stage": e["stage"], "accepted_for_next_stage": not blockers,
            "blockers": blockers, "rework": rework,
            "limits": "Review record validation only; not release or independent approval."}


def require_approval(review, evidence_path):
    result = assess(review, evidence_path)
    require(result["accepted_for_next_stage"], "; ".join(result["blockers"]))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("review", type=Path, help="completed or rejected hierarchy review JSON")
    args = p.parse_args()
    review = load(args.review)
    result = assess(review, args.review.parent / review["evidence"])
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if not result["accepted_for_next_stage"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
