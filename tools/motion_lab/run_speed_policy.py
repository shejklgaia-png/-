"""Shared SERA RUN speed contract, read from the game's literal GDScript data.
No Godot execution, authored-track modification or automatic visual approval.
"""
import json
import math
import re
from pathlib import Path

_POLICY = Path(__file__).resolve().parents[2] / "scripts" / "sera_run_speed_policy.gd"

def parameters(speed_m_s: float) -> dict:
    if not math.isfinite(speed_m_s) or speed_m_s < 0:
        raise ValueError("non-negative finite speed required")
    source = _POLICY.read_text(encoding="utf-8")
    reference = float(re.search(r"^const REFERENCE_SPEED: float = (.+)$", source, re.M).group(1))
    points = json.loads(re.search(r"^const RATE_POINTS = (.+)$", source, re.M).group(1))
    ratio = min(points[-1][0], max(points[0][0], speed_m_s / reference))
    rate = points[-1][1]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if ratio <= x1:
            rate = y0 + (y1-y0)*(ratio-x0)/(x1-x0)
            break
    return {"schema": "sera.run_speed.v1", "speed_m_s": speed_m_s,
            "reference_m_s": reference, "clamped_ratio": ratio, "cadence": rate,
            "stride_target": ratio/rate, "period_multiplier": 1/rate,
            "status": "target_only_rigid_reach_and_visual_review_required"}

if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("speed_m_s", type=float)
    print(json.dumps(parameters(parser.parse_args().speed_m_s), indent=2))
