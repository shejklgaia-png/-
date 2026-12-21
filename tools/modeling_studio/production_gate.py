"""Modesta production readiness audit. Build success is not artistic or release approval.
A recorded human/AI observation is not automatically independent or true.
Never publishes, deploys, changes models, or modifies game CI.
"""
import argparse
import hashlib
import json
from pathlib import Path

FORMAT = "SERA_MODESTA_PRODUCTION_REVIEW_V1"
VIEWS = ("front", "back", "left", "right", "top", "bottom", "front_3q", "back_3q")
CRITERIA = ("silhouette", "volume", "planes", "mechanism", "armor", "detail",
            "structure", "reference_fidelity", "visual_design", "game_render",
            "local_browser", "https_browser", "android_device", "knowledge_feedback")
# N/A is permitted only for a genuinely absent target, never an unavailable test.
NA_ALLOWED = {"mechanism", "armor", "reference_fidelity"}
VISUAL = {"silhouette", "volume", "planes", "armor", "detail", "visual_design",
          "reference_fidelity"}
BROWSER = {"local_browser", "https_browser", "android_device", "game_render"}

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def load(path):
    return json.loads(path.read_text(encoding="utf-8"))

def safe(root, name):
    p = Path(name)
    target = (root / p).resolve()
    if p.is_absolute() or ".." in p.parts or not target.is_relative_to(root.resolve()):
        raise ValueError("unsafe evidence path: " + name)
    return target

def verified(root, files):
    for name, expected in files.items():
        p = safe(root, name)
        if not p.is_file() or sha(p) != expected:
            raise ValueError("missing/changed evidence: " + name)

def base(root):
    e = load(root / "quad_evidence.json")
    if e.get("format") != "SERA_QUAD_EVIDENCE_V1" or e.get("geometry_gate") != "passed":
        raise ValueError("valid quad evidence required")
    files = e["files"]
    if not {"model.blend", "model.glb", "quad_geometry.json", "mesh_report.json",
            "projections.json", *(v + ".png" for v in VIEWS)} <= set(files):
        raise ValueError("required model/render evidence missing")
    verified(root, files)
    g = load(root / "quad_geometry.json")
    rows = g.get("parts", [])
    zero = ("non_quads", "smooth_faces", "non_manifold_edges", "degenerate_faces", "loose_vertices")
    if not g.get("passed") or not rows or not all(
        r.get("passed") is True and r.get("faces", 0) > 0
        and r.get("signed_volume_m3", 0) > 0
        and all(r.get(k) == 0 for k in zero) for r in rows):
        raise ValueError("quad geometry gate not passed")
    return e, rows

def template(root):
    # Do not copy knowledge snapshots or tokens into a publication receipt.
    e, rows = base(root)
    return {"format": FORMAT, "asset_id": e["asset_id"], "stage": e["stage"],
            "evidence_sha256": sha(root / "quad_evidence.json"),
            "model_sha256": e["files"]["model.glb"],
            "reviewer": "", "knowledge_ids": [], "intent": "",
            "checks": {k: {"status": "pending", "observation": "", "evidence": {},
                            "requested_change": "", "preserve": [], "parts": []}
                       for k in CRITERIA},
            "publication": {"project_id": "", "version": "", "url": "",
                            "path": "", "kind": "unregistered", "files": {},
                            "manifest": "", "manifest_sha256": ""},
            "limits": "Pending template. Review does not approve game adoption."}

def assess(root, review, publication_root=None):
    e, rows = base(root)
    if (review.get("format") != FORMAT or review.get("asset_id") != e["asset_id"]
        or review.get("stage") != e["stage"]
        or review.get("evidence_sha256") != sha(root / "quad_evidence.json")
        or review.get("model_sha256") != e["files"]["model.glb"]):
        raise ValueError("review belongs to a different artifact")
    checks = review.get("checks", {})
    if set(checks) != set(CRITERIA):
        raise ValueError("criteria missing or unexpected")
    names = {r["part"] for r in rows}
    if len(names) != len(rows):
        raise ValueError("duplicate mesh part names")
    blockers, corrections, accepted = [], [], []
    if e.get("blueprint_candidate"):
        blockers.append("private blueprint candidate: accepted blueprint rebuild required")
    if not str(review.get("reviewer", "")).strip() or not str(review.get("intent", "")).strip():
        blockers.append("reviewer/design intent missing")
    if not review.get("knowledge_ids"):
        blockers.append("knowledge references missing")
    from shape_knowledge_gate import assess as assess_shape_knowledge
    blockers.extend(assess_shape_knowledge(root, names))
    for key in CRITERIA:
        item = checks[key]
        st = item.get("status")
        note = item.get("observation", "")
        evidence = item.get("evidence", {})
        if st not in ("pending", "accepted", "rejected", "not_applicable"):
            raise ValueError("invalid review status: " + key)
        if st == "not_applicable" and key in NA_ALLOWED and str(note).strip():
            accepted.append(key)
            continue
        if st == "accepted" and str(note).strip() and evidence:
            verified(root, evidence)
            if key in VISUAL and (not set(item.get("parts", [])) == names
                    or not any(n.endswith(".png") for n in evidence)):
                blockers.append(key + ": part coverage / image evidence missing")
                continue
            if key in BROWSER:
                if not any(n.endswith(".png") for n in evidence) or not any(n.endswith(".json") for n in evidence):
                    blockers.append(key + ": screenshot and browser/render receipt required")
                    continue
                # Explicit observation of the exact model AND published viewer files.
                pub = review["publication"]
                if (item.get("model_sha256") != review["model_sha256"]
                    or not pub.get("files") or item.get("viewer_files") != pub["files"]):
                    blockers.append(key + ": browser/model version mismatch")
                    continue
            accepted.append(key)
        else:
            blockers.append(key + ": " + str(st))
            if st == "rejected":
                corrections.append({"criterion": key, "parts": item.get("parts", []),
                                    "requested_change": item.get("requested_change", ""),
                                    "preserve": item.get("preserve", [])})
                if not item.get("requested_change") or not item.get("preserve"):
                    blockers.append(key + ": correction/preservation missing")
    pub = review["publication"]
    registered = False
    if publication_root is not None and pub.get("kind") in ("native", "provisional"):
        try:
            if not pub.get("files") or pub["path"] not in pub["files"]:
                raise ValueError("published entry missing")
            if pub["kind"] == "native" and not all(any(n.endswith(ext) for n in pub["files"]) for ext in (".wasm", ".pck", ".js", ".html")):
                raise ValueError("native export file inventory incomplete")
            verified(publication_root, pub["files"])
            mp = safe(publication_root, pub["manifest"])
            if sha(mp) != pub["manifest_sha256"]:
                raise ValueError("manifest hash mismatch")
            projects = load(mp)["projects"]
            p = next(x for x in projects if x["id"] == pub["project_id"])
            v = next(x for x in p["versions"] if x["version"] == pub["version"])
            if (p["latest"] != pub["version"] or v["path"] != pub["path"]
                or v.get("source_glb_sha256") != review["model_sha256"]):
                raise ValueError("portal latest/model binding mismatch")
            data = safe(publication_root, pub["path"]).read_bytes()
            git_sha = hashlib.sha1(("blob %d" % len(data)).encode()+b"\0"+data).hexdigest()
            if v.get("git_blob_sha") != git_sha:
                raise ValueError("portal entry blob mismatch")
            expected_url = "https://shejklgaia-png.github.io/Create_Tool/" + pub["path"]
            if pub.get("url") != expected_url:
                raise ValueError("wrong portal URL")
            registered = True
        except (KeyError, ValueError, StopIteration, OSError) as exc:
            blockers.append("publication: " + str(exc))
    if not registered:
        blockers.append("publication: registered bytes not verified")
    if pub.get("kind") != "native":
        blockers.append("publication: native game rendering not established")
    if e.get("shape_hierarchy") != "SERA_SHAPE_HIERARCHY_V1":
        blockers.append("legacy artifact: complete staged shape review not established")
    else:
        from shape_hierarchy_review import assess as assess_stage
        sr = root / "shape_hierarchy_review.json"
        if not sr.is_file() or not assess_stage(load(sr), root / "quad_evidence.json")["accepted_for_next_stage"]:
            blockers.append("current stage shape review not accepted")
    if e.get("stage") != "detail":
        blockers.append("not final detail stage")
    return {"format": "SERA_MODESTA_PRODUCTION_STATUS_V1", "asset_id": e["asset_id"],
            "geometry_passed": True, "source_integrity": True,
            "original_quads": sum(r["faces"] for r in rows), "part_count": len(rows),
            "accepted_checks": accepted, "registered": registered,
            "local_viewer_verified": registered and "local_browser" in accepted,
            "https_viewer_verified": registered and "https_browser" in accepted,
            "android_verified": registered and "android_device" in accepted,
            "ready_for_user_final_review": not blockers, "game_adoption": "separate_approval_required",
            "blockers": blockers, "corrections": corrections,
            "limits": "Evidence binding and explicit review records only, not autonomous art judgment, independent-review proof, or live browser execution."}

def initialize(root):
    path = root / "production_review.json"
    if path.exists():
        raise ValueError("refuse to overwrite review")
    path.write_text(json.dumps(template(root), ensure_ascii=False, indent=2)+"\n", encoding="utf-8")

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("command", choices=("init", "audit"))
    p.add_argument("root", type=Path)
    p.add_argument("--publication-root", type=Path)
    p.add_argument("--require-ready", action="store_true")
    a = p.parse_args()
    if a.command == "init":
        initialize(a.root)
    else:
        result = assess(a.root, load(a.root/"production_review.json"), a.publication_root)
        print(json.dumps(result, ensure_ascii=False, indent=2))
        if a.require_ready and not result["ready_for_user_final_review"]:
            raise SystemExit(1)

if __name__ == "__main__":
    main()
