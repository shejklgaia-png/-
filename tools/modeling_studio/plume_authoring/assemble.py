"""Dedicated studio adapter for the new plume master, from an empty Blender scene."""
import hashlib
import json
import os
from pathlib import Path
import shutil

import bpy
from mathutils import Vector


def studio_framing(objects, directions):
    """Measure one common orthographic scale and center on actual geometry."""
    points = [obj.matrix_world @ v.co for obj in objects if obj.type == 'MESH' for v in obj.data.vertices]
    if not points:
        raise ValueError("No points to project")
    frames = {}
    width = 0.0
    for label, axis in directions.items():
        view = Vector(axis).normalized()
        right = Vector((1, 0, 0)) if abs(view.z) > .999 else Vector((0, 0, 1)).cross(view).normalized()
        up = view.cross(right)
        center = Vector((0, 0, 0))
        for unit in (right, up, view):
            values = [point.dot(unit) for point in points]
            lo, hi = min(values), max(values)
            center += unit * ((hi + lo) * .5)
            if unit != view:
                width = max(width, hi - lo)
        frames[label] = {"target": list(center)}
    for cfg in frames.values():
        cfg["ortho_scale"] = width * 1.128
    return frames


def assemble(spec, out, directions):
    options = spec["plume_authoring"]
    source = Path(__file__).with_name("core.py")
    if hashlib.sha256(source.read_bytes()).hexdigest() != options["source_sha256"]:
        raise ValueError("Plume editing source has changed")
    if spec["quad_authoring"]["asset_id"] != "SERA_PLUME_MASTER":
        raise ValueError("Wrong asset scope")
    before = Path.cwd()
    private = out / "authoring"
    private.mkdir()
    (private / "export").mkdir()
    try:
        os.chdir(private)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.name = "Plume"
        scene.unit_settings.system = "METRIC"
        scene.render.fps = 30
        from . import core
        result = core.build(stage="final")
        (private / "build_info.json").write_text(json.dumps(result, ensure_ascii=False, default=str, indent=2))
        for extension in ("blend", "glb"):
            shutil.move(private / "export" / ("KITE." + extension), out / ("model." + extension))
    finally:
        os.chdir(before)
    bpy.ops.wm.open_mainfile(filepath=str(out / "model.blend"), load_ui=False)
    bpy.context.view_layer.update()
    objects = list(bpy.context.scene.objects)
    spec["review_cameras"] = studio_framing(objects, directions)
    (out / "plume_cameras.json").write_text(json.dumps(spec["review_cameras"], indent=2))
    return objects
