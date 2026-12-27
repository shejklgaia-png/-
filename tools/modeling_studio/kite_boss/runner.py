"""Animate the dedicated KITE model inside Modeling Studio, retaining its GLB clips."""
import hashlib
import json
import os
import shutil
from pathlib import Path

import bpy


def build_candidate(config, out):
    source = Path(__file__).with_name("core.py")
    if hashlib.sha256(source.read_bytes()).hexdigest() != config["source_sha256"]:
        raise ValueError("Mismatched KITE model recipe")
    cwd = Path.cwd()
    scratch = out / "authoring"
    scratch.mkdir()
    (scratch / "export").mkdir()
    try:
        os.chdir(scratch)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.name = "SERA KITE"
        scene.unit_settings.system = "METRIC"
        scene.render.fps = 30
        from . import core
        report = core.build(stage=config["stage"])
        (scratch / "model.json").write_text(json.dumps(report, ensure_ascii=False, indent=2))
        for suffix in ("glb", "blend"):
            shutil.move(scratch / "export" / ("KITE." + suffix), out / ("model." + suffix))
    finally:
        os.chdir(cwd)
    bpy.ops.wm.open_mainfile(filepath=str(out / "model.blend"), load_ui=False)
    bpy.context.view_layer.update()
    return list(bpy.context.scene.objects)
