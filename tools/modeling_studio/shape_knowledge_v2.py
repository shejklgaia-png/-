"""Opt-in unit exemptions and version-bound local mesh landmark selections."""
import final_shape_surface as surf
import hashlib
import json
from pathlib import Path

PLAN = "SERA_SHAPE_PLAN_V2"
BINDINGS = "SERA_SHAPE_BINDINGS_V1"
PART_ROLES = {"appearance", "function", "simple_internal", "common_standard", "unchanged"}
N_A_ROLES = {"simple_internal", "common_standard", "unchanged"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def nonempty(value):
    return isinstance(value, str) and bool(value.strip())


def is_digest(value):
    return isinstance(value, str) and len(value) == 64 and all(c in "0123456789abcdef" for c in value)


def fingerprint(data):
    # No source files, object IDs or cross-file ordering enter this digest.
    wire = json.dumps(data, sort_keys=True, allow_nan=False, separators=(",", ":"),
                      ensure_ascii=False)
    return hashlib.sha256(wire.encode("utf8")).hexdigest()


def evidence_path(root, relative):
    require(nonempty(relative), "invalid source evidence path")
    root = Path(root).resolve()
    p = Path(relative)
    full = (root / p).resolve()
    require(not p.is_absolute() and ".." not in p.parts and full.is_relative_to(root),
            "invalid source evidence path")
    return full


def check_plan(plan, units, coverage):
    parts = plan.get("parts")
    require(nonempty(plan.get("revision")), "V2 revision required")
    require(isinstance(parts, dict) and set(parts) == set(coverage)
            and all(isinstance(role, str) and role in PART_ROLES for role in parts.values()),
            "V2 part roles and declared targets must match")
    for uid, unit in units.items():
        if unit["status"] != "not_applicable":
            require("exemptions" not in unit, uid + ": exemptions require not_applicable")
            continue
        exemptions = unit.get("exemptions")
        require(isinstance(exemptions, dict) and set(exemptions) == set(unit["targets"]),
                uid + ": exemptions must cover every target")
        for target, ex in exemptions.items():
            require(isinstance(ex, dict), uid + ": exemption record required")
            basis = ex.get("basis")
            require(basis == "absent_feature" or
                    (isinstance(basis, str) and basis in N_A_ROLES and basis == parts[target]),
                    uid + ": exemption basis does not match part role")
            files = ex.get("evidence")
            require(isinstance(files, dict) and files
                    and all(nonempty(p) and is_digest(sha) for p, sha in files.items()),
                    uid + ": exemption evidence paths and SHA-256 required")
    for target, role in parts.items():
        if role in {"appearance", "function"}:
            # Unresolved can be recorded before modeling; measured/final review
            # both block all unresolved units and never promote them to adoption.
            require(any(u["kind"] == "detail" and u["status"] in {"adopt", "unresolved"}
                        and target in u["targets"] for u in units.values()),
                    target + ": no adopted detail reference")


def check_exemptions(units, source_dir):
    verified = {}
    for uid, unit in units.items():
        for files in unit.get("exemptions", {}).values():
            for relative, expected in files["evidence"].items():
                path = evidence_path(source_dir, relative)
                require(path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == expected,
                        uid + ": exemption evidence missing/changed: " + relative)
                verified[relative] = expected
    return verified


def check_exemption_receipt(units, verified):
    declared = {path: digest for unit in units.values()
                for exemption in unit.get("exemptions", {}).values()
                for path, digest in exemption["evidence"].items()}
    require(verified == declared, "V2 exemption evidence receipt mismatch")


def check_landmarks(uid, measurement):
    names = measurement.get("landmarks")
    if measurement["kind"] in surf.EXT:
        require(isinstance(names,list),uid+": expected landmark list")
        surf.layout(measurement)
        n=len(names)
    else:
        n = 2 if measurement["kind"] == "distance" else 3
    require(isinstance(names, list) and len(names) == n and all(nonempty(x) for x in names)
            and len(set(names)) == n and "vertices" not in measurement,
            uid + ": use distinct named landmarks, not vertex indices, in a V2 plan")
    require(nonempty(measurement.get("section")) and
            measurement.get("coordinate_system") == "Blender object local",
            uid + ": measurement section and local coordinate frame required")


def mesh_descriptor(meshes):
    # Ordered source vertex coordinates and polygon vertex loops. Any re-index,
    # deform or merge invalidates old raw index selections, even if GLB looks similar.
    return {name: fingerprint({"vertices": [list(v.co) for v in obj.data.vertices],
                               "polygons": [list(p.vertices) for p in obj.data.polygons]})
            for name, obj in sorted(meshes.items())}


def check_bindings(bindings, plan_definition_sha256, mesh_sha256, units):
    require(isinstance(bindings, dict), "shape bindings missing")
    require(bindings.get("format") == BINDINGS, "shape bindings format")
    require(bindings.get("plan_sha256") == plan_definition_sha256,
            "shape bindings plan mismatch")
    require(bindings.get("meshes") == mesh_sha256, "shape bindings mesh mismatch")
    by_unit = bindings.get("units")
    adopted = {uid: u for uid, u in units.items() if u["status"] == "adopt"}
    require(isinstance(by_unit, dict) and set(by_unit) == set(adopted),
            "shape bindings unit coverage")
    for uid, unit in adopted.items():
        row = by_unit[uid]
        require(isinstance(row, dict) and set(row) == {m["id"] for m in unit["measurements"]},
                uid + ": shape bindings measurement coverage")
        for measurement in unit["measurements"]:
            mid = measurement["id"]
            entry = row[mid]
            label = uid + "/" + mid
            require(isinstance(entry, dict) and entry.get("landmarks") == measurement["landmarks"],
                    label + ": landmark mismatch")
            vertices = entry.get("vertices")
            require(isinstance(vertices, list) and len(vertices) == len(measurement["landmarks"])
                    and all(type(i) is int and i >= 0 for i in vertices)
                    and len(set(vertices)) == len(vertices), label + ": invalid binding indices")
    return by_unit


def check_measurement_records(units, measured, bindings, counts):
    expected = {uid for uid, unit in units.items() if unit["status"] == "adopt"}
    require(isinstance(measured, dict) and set(measured) == expected, "V2 measurement units mismatch")
    for uid in sorted(expected):
        planned = units[uid]["measurements"]
        actual = measured[uid]
        require(isinstance(actual, list) and all(isinstance(m, dict) for m in actual), "V2 measurement records invalid")
        by_id = {m.get("id"): m for m in actual}
        require(len(planned) == len(actual) == len(by_id)
                and set(by_id) == {m["id"] for m in planned}, uid + ": V2 measurement ID coverage")
        for m in planned:
            raw = by_id[m["id"]]
            vertex = bindings[uid][m["id"]]["vertices"]
            require(raw.get("vertices") == vertex, uid + ": measured/bound vertex mismatch")
            require(all(v < counts[m["object"]] for v in vertex), uid + ": vertex index out of range")
            require(all(raw.get(field) == m[field] for field in
                        ("object", "kind", "landmarks", "section", "target", "tolerance")),
                    uid + ": measured/plan spec mismatch")
            value = raw.get("value")
            unit = "deg" if m["kind"] in ("angle","face_normal_angle") else "m"
            require(raw.get("unit") == unit and raw.get("passed") is True
                    and type(value) in (int, float) and abs(value-m["target"]) <= m["tolerance"],
                    uid + ": measured value missing or outside frozen tolerance")
