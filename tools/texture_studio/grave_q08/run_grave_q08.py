"""Run the real Texture Studio CLI for the six GRAVE Q08 candidates.
No automatic acceptance; output remains pending visual review and reconstruction.
Run from a checked-out SERA repository, not CI.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
STUDIO = HERE.parent
sys.path.insert(0, str(STUDIO))
from ai_pipeline import geometry, load

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("output", type=Path)
    ap.add_argument("--variant", choices=["T1","T2","T3","T4","T5","T6"], action="append")
    ap.add_argument("--plans", type=Path, default=HERE/"plans.json")
    args = ap.parse_args()
    mesh_path = HERE/"mesh.json"
    mesh = load(mesh_path)
    bundle = load(args.plans)
    if bundle["geometry_blob"] != mesh["source_blob"]:
        raise ValueError("GRAVE source mismatch")
    digest = geometry(mesh)[-1]
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    for variant in bundle["variants"]:
        if args.variant and variant["id"] not in args.variant:
            continue
        target = output/variant["id"]
        target.mkdir(exist_ok=True)
        for name, source in variant["passes"].items():
            plan = dict(source, geometry_sha256=digest)
            if plan["ambient"] != 1 or plan["direct"] != 0:
                raise ValueError("Lighting must not be baked into recolorable maps")
            plan_path = target/(name+"_input.json")
            plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2), encoding="utf-8")
            subprocess.run([sys.executable, str(STUDIO/"ai_pipeline.py"), str(mesh_path), str(plan_path), str(target/name)], check=True)
        (target/"material_contract.json").write_text(json.dumps({
            "geometry_sha256":digest, "geometry_blob":mesh["source_blob"],
            "part_names":mesh["part_names"], "part_materials":bundle["part_materials"],
            "materials":variant["materials"], "color_contract":bundle["color_contract"],
            "maps": {k:k+"/albedo.png" for k in variant["passes"]},
            "mask_source":"detail/face_part_id.png plus mesh.face_material and part_names",
            "status":"pending_visual_review_and_reconstruction",
        }, ensure_ascii=False, indent=2), encoding="utf-8")
    print("Texsta outputs are candidates only; review and rebuild before release.")

if __name__ == "__main__":
    main()
