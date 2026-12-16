#!/usr/bin/env python3
"""Add standard cross-chat SERA model provenance to each native PNG capture.

No image synthesis/recompression: tEXt is inserted after IHDR while the
original Godot framebuffer IDAT and its CRC remain byte-for-byte unchanged.
"""
from __future__ import annotations
import hashlib
import json
import struct
import zlib
from pathlib import Path

try:
    from .read_sera_icon_png import read_png_metadata
except ImportError:
    from read_sera_icon_png import read_png_metadata

# Production asset registration reads only the live equipment catalog and
# existing icon manifest. It must not depend on CI/test utilities.
ROOT = Path(__file__).resolve().parents[2]
TARGET = ROOT / "assets/ui/sera_equipment_icons"
MANIFEST_PATH = TARGET / "manifest.json"
CATALOG_PATH = ROOT / "scripts/sera_prototype_catalog.gd"


def catalog_entries() -> dict:
    import re

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    order_match = re.search(r"(?m)^const ORDER = (\[[^\n]+\])", CATALOG_PATH.read_text(encoding="utf-8"))
    if order_match is None:
        raise ValueError("Live equipment catalog order not found")
    order = json.loads(order_match.group(1))
    items = manifest.get("items", {})
    if set(order) != set(items):
        raise ValueError("Native icon manifest and live equipment catalog differ")
    return {blueprint: items[blueprint] for blueprint in order}

# One approved H02 preset supplies the exact camera/scale to all 19 icons.
# Other blueprint IDs retain their own original model and material sources.
PRESET_PATH = ROOT / "assets/ui/sera_icon_presets/H02.json"
SHARED_PRESET = json.loads(PRESET_PATH.read_text(encoding="utf-8"))
PRESET_RENDER = SHARED_PRESET["render"]
PRESET_ANGLES = PRESET_RENDER["model_rotation_deg"]
OBLIQUE_POSE = tuple(float(PRESET_ANGLES[axis]) for axis in ("x", "y", "z"))
CAMERA_AUTO_FIT = float(PRESET_RENDER["auto_fit"])
ANGLES = {slot: OBLIQUE_POSE for slot in (
    "head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l")}
KEY = b"SERA_ICON_MANIFEST_V1"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
# Each source is sampled at 4x; reconstruction is finalized at the UI size.
# Widths here must match CAPTURE_PROFILES in sera_all_native_capture.gd.
CAPTURE_PROFILES = {
    "full": {"pixels": 512, "inner": 1.0, "outer": 4.0,
             "convex": 3.0, "seam": 2.0},
    "warehouse": {"pixels": 82, "inner": 1.0, "outer": 1.25,
                  "convex": 0.75, "seam": 0.75},
    "craft": {"pixels": 96, "inner": 1.0, "outer": 1.5,
              "convex": 1.0, "seam": 1.0},
}


def _chunk(kind: bytes, data: bytes) -> bytes:
    return (struct.pack(">I", len(data)) + kind + data +
            struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))


def icon_relpath(id_: str, profile_name: str) -> Path:
    return Path(id_ + ".png") if profile_name == "full" else Path(profile_name) / (id_ + ".png")


def annotate_one(id_: str, entry: dict, profile_name: str = "full",
                 directory: Path = TARGET) -> dict:
    profile = CAPTURE_PROFILES[profile_name]
    pixels = int(profile["pixels"])
    path = directory / icon_relpath(id_, profile_name)
    source_path = Path(entry["source_model"])
    if source_path.is_absolute() or ".." in source_path.parts:
        raise ValueError(f"{id_}: model path must be repository-relative")
    model_path = ROOT / source_path
    model_bytes = model_path.read_bytes()
    model = json.loads(model_bytes) if model_path.suffix in (".bbmodel", ".json") else {}
    source_path = source_path.as_posix()
    sha = hashlib.sha256(model_bytes).hexdigest()
    relative_preset = Path(entry.get("preset", PRESET_PATH.relative_to(ROOT)))
    preset_bytes = (ROOT / relative_preset).read_bytes()
    preset_render = json.loads(preset_bytes)["render"]
    factor = float(entry.get("preset_frame_fit_factor", 1.0))
    angles = entry.get("angles", preset_render["model_rotation_deg"])
    record = {
        "format": "SERA_ICON_PNG_V1",
        "source": {
            "filename": model_path.name,
            "repository_path": source_path,
            "name": model.get("name", model_path.stem),
            "fingerprint": sha,
            "fingerprint_algorithm": "SHA-256",
            "element_count": len(model["elements"]) if "elements" in model else len(
                model.get("parts", [])) or int(entry.get("captured_meshes", 0)),
        },
        "equipment": {
            "blueprint_id": id_, "slot": entry["slot"],
            "rig_set": entry["rig_set"],
        },
        "render": {
            "profile": profile_name,
            "engine": preset_render["engine"],
            "camera": "orthographic_front",
            "model_rotation_deg": angles,
            "auto_fit": preset_render["auto_fit"],
            "model_scale": preset_render["model_scale"] * factor,
            "pan_clip": {axis: value * factor for axis, value in preset_render["pan_clip"].items()},
            "preset": relative_preset.as_posix(),
            "preset_sha256": hashlib.sha256(preset_bytes).hexdigest(),
            "preset_frame_fit_factor": factor,
            # Camera rotation remains the approved H02 preset; the offline
            # ink widths are a dedicated override for the generated PNGs.
            "outline": {
                "enabled": True,
                "color": "#17212F",
                "silhouette_inner_px": profile["inner"],
                "silhouette_outer_px": profile["outer"],
                "convex_px": profile["convex"],
                "mesh_contact_px": profile["seam"],
                "crease_degrees": 80,
                "rendered_at_px": pixels,
            },
            "image": {**preset_render["image"], "width": pixels,
                      "height": pixels},
            "mesh_transform": "Installed SeraRig MeshInstance3D global transforms",
            "texture_source": "Original in-game SeraRig mesh/material",
            "pixel_reconstruction": {
                "supersample": 4,
                "id_reduce": "3x3 visible mesh ID vote",
                "contours": "integer pixel silhouette/contact at final resolution",
                "alpha": "binary, transparent outside",
            },
        },
        "capture_backend": "Godot GL Compatibility native SubViewport",
        "materials": "SeraRig original mesh material_override",
        "outline": "NEXUS RGB ID + shaders/sera_icon_capture_visible_id_ink.gdshader + scripts/sera_base_facility_crease_geometry.gd + shaders/sera_icon_capture_convex_ink.gdshader",
        "lighting": "scripts/main.gd::_build_world",
    }
    if id_ == "H05" and source_path == "assets/grave_h05/mesh.json":
        if model.get("format") != "SERA_GRAVE_RUNTIME_ARRAY_V1" or len(model.get("parts", [])) != 59:
            raise ValueError("Invalid GRAVE runtime source")
        record["source"].update(
            name="GRAVE R13", element_count=59,
            runtime_mesh_sha256=hashlib.sha256((model_path.parent / "mesh.bin").read_bytes()).hexdigest(),
            surface_transfer_sha256=hashlib.sha256((model_path.parent / "detail.png").read_bytes()).hexdigest(),
        )
    # Record the actual shape inputs when the catalog source is a design plan.
    live_models = {
        "T03": "tools/equipment_intake/r24_model.scn",
        "B03": "tools/equipment_intake/bst_s01_r03.glb",
    }
    runtime_path = live_models.get(id_, source_path)
    record["source"]["native_model_path"] = runtime_path
    record["source"]["native_model_sha256"] = hashlib.sha256(
        (ROOT / runtime_path).read_bytes()).hexdigest()
    if "captured_meshes" in entry:
        record["source"]["native_mesh_count"] = int(entry["captured_meshes"])
    # Every captured part uses the exact camera, framing, and outline preset.
    png = path.read_bytes()
    if not png.startswith(PNG_SIGNATURE) or png[12:16] != b"IHDR":
        raise ValueError(f"{id_}: invalid Godot capture PNG")
    w, h, depth, color, _, _, _ = struct.unpack(">IIBBBBB", png[16:29])
    if (w, h, depth, color) != (pixels, pixels, 8, 6):
        raise ValueError(
            f"{id_}/{profile_name}: native screenshot is not RGBA {pixels}")
    payload = KEY + b"\x00" + json.dumps(
        record, ensure_ascii=True, separators=(",", ":")).encode("ascii")
    ihdr_end = 8 + 12 + struct.unpack(">I", png[8:12])[0]
    if png[ihdr_end + 4:ihdr_end + 8] == b"tEXt":
        raise ValueError(f"{id_}: screenshot already carries metadata")
    path.write_bytes(png[:ihdr_end] + _chunk(b"tEXt", payload) + png[ihdr_end:])
    actual = read_png_metadata(path)
    if actual != record:
        raise ValueError(f"{id_}: cross-chat metadata failed roundtrip")
    return record


def annotate_all() -> None:
    # Run only after the actual Godot native batch capture has generated the
    # transparent PNG files. Refresh hashes from those files, never from mocks.
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    records = catalog_entries()
    for id_, entry in records.items():
        provenance = annotate_one(id_, entry)
        manifest["items"][id_]["source_sha256"] = provenance["source"]["fingerprint"]
        manifest["items"][id_]["png_sha256"] = hashlib.sha256(
            (TARGET / (id_ + ".png")).read_bytes()
        ).hexdigest()
        manifest["items"][id_]["capture"] = (
            "SERA Godot GL Compatibility / 4x sampled shading + final-pixel RGB ID and convex reconstruction")
        variants = {}
        for profile_name in ("warehouse", "craft"):
            profile = CAPTURE_PROFILES[profile_name]
            annotate_one(id_, entry, profile_name)
            png_path = TARGET / profile_name / (id_ + ".png")
            variants[profile_name] = {
                "path": "assets/ui/sera_equipment_icons/"
                        + profile_name + "/" + id_ + ".png",
                "size": int(profile["pixels"]),
                "png_sha256": hashlib.sha256(png_path.read_bytes()).hexdigest(),
                "outline": {key: profile[key] for key in (
                    "inner", "outer", "convex", "seam")},
            }
        manifest["items"][id_]["variants"] = variants
    manifest["count"] = len(records)
    manifest["display_profiles"] = {
        key: value for key, value in CAPTURE_PROFILES.items()}
    manifest["capture_preset"] = "assets/ui/sera_icon_presets/H02.json"
    manifest["outline_pipeline"] = (
        "ICON ONLY: silhouette inner 1px outer 4px; convex corners 3px; mesh seams 2px")
    MANIFEST_PATH.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8")
    print("SERA_NATIVE_EQUIPMENT_METADATA_UPDATED parts=", len(records), "images=", len(records) * len(CAPTURE_PROFILES))


def annotate_missing(staging: Path) -> None:
    """Accept only fresh native captures; preserve all previously saved icons."""
    import re

    receipt = json.loads((staging / "capture_receipt.json").read_text(encoding="utf-8"))
    captures = receipt["captures"]
    if not captures:
        if receipt["images"] != 0:
            raise ValueError("Native capture receipt is incomplete")
        print("SERA_NATIVE_EQUIPMENT_NO_MISSING_ICONS")
        return
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    items = manifest["items"]
    capture_name = "SERA Godot GL Compatibility / 4x sampled shading + final-pixel RGB ID and convex reconstruction"
    prepared: dict[Path, bytes] = {}
    for entry in captures:
        id_ = entry["blueprint_id"]
        if not re.fullmatch(r"[A-Z][A-Z0-9]+", id_) or int(entry["captured_meshes"]) < 1:
            raise ValueError(f"{id_}: invalid native capture identity")
        item = items.setdefault(id_, {k: entry[k] for k in (
            "name", "slot", "rig_set", "source_model")})
        for profile_name in entry["profiles"]:
            if profile_name not in CAPTURE_PROFILES:
                raise ValueError(f"{id_}: invalid native capture profile")
            relative = icon_relpath(id_, profile_name)
            target = TARGET / relative
            if target.exists() or target in prepared:
                raise ValueError(f"Refusing to overwrite {target}")
            record = annotate_one(id_, entry, profile_name, staging)
            payload = (staging / relative).read_bytes()
            prepared[target] = payload
            digest = hashlib.sha256(payload).hexdigest()
            if profile_name == "full":
                item["source_sha256"] = record["source"]["fingerprint"]
                item["png_sha256"] = digest
                item["capture"] = capture_name
                item["native_model"] = record["source"]["native_model_path"]
                item["native_source_sha256"] = record["source"]["native_model_sha256"]
                item["capture_preset"] = record["render"]["preset"]
                item["capture_preset_sha256"] = record["render"]["preset_sha256"]
                item["preset_frame_fit_factor"] = record["render"]["preset_frame_fit_factor"]
            else:
                profile = CAPTURE_PROFILES[profile_name]
                item.setdefault("variants", {})[profile_name] = {
                    "path": target.relative_to(ROOT).as_posix(),
                    "size": profile["pixels"], "png_sha256": digest,
                    "capture": capture_name,
                    "source_sha256": record["source"]["fingerprint"],
                    "native_source_sha256": record["source"]["native_model_sha256"],
                    "outline": {key: profile[key] for key in ("inner", "outer", "convex", "seam")},
                }
    if len(prepared) != receipt["images"]:
        raise ValueError("Native capture receipt and image count differ")
    # Exclusive creation preserves previously adopted images even with an
    # overlapping local invocation. Record the batch only once after all writes.
    for target, payload in prepared.items():
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as f:
            f.write(payload)
    manifest["count"] = len(items)
    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                             encoding="utf-8")
    print(f"SERA_NATIVE_EQUIPMENT_REGISTERED parts={len(captures)} images={len(prepared)}")


if __name__ == "__main__":
    annotate_all()
