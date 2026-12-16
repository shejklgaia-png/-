#!/usr/bin/env python3
"""Produce only missing native equipment icons. Never overwrite existing PNGs."""
from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from tag_all_icons import annotate_missing

ROOT = Path(__file__).resolve().parents[2]
CAPTURE = ROOT / "tools/icon_studio/sera_all_native_capture.gd"


def main() -> None:
    engine = os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
    if not engine:
        raise SystemExit("Godot GL Compatibility executable not found. Set GODOT_BIN.")
    # Asset production; the native framebuffer needs a graphics/display context.
    # Nothing is written into the game until every requested profile is captured.
    with tempfile.TemporaryDirectory(prefix="sera-native-icons-") as temp:
        staging = Path(temp)
        subprocess.run([
            engine, "--path", str(ROOT), "--rendering-method", "gl_compatibility",
            "--script", str(CAPTURE),
        ], cwd=ROOT, env={**os.environ, "SERA_ICON_STAGING_DIR": str(staging)},
            check=True)
        annotate_missing(staging)


if __name__ == "__main__":
    main()
