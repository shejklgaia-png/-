"""xatlas proposal for the existing Parts Factory face-corner UV handoff.
Never marks a generated proposal as the required AI_MANUAL_FACE layout.
"""
import argparse
import hashlib
import json
from pathlib import Path
from importlib.metadata import version

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def propose(handoff, output, padding=8, density_scale=1.0):
    import numpy as np
    import xatlas
    gpath = handoff / "face_geometry.json"
    g = json.loads(gpath.read_text(encoding="utf-8"))
    h = json.loads((handoff / "handoff.json").read_text(encoding="utf-8"))
    if (g.get("format") != "SERA_PF_FACE_GEOMETRY_V4"
            or h.get("format") != "SERA_PF_TEXTURE_HANDOFF_V4"
            or h["face_geometry_sha256"] != sha(gpath)
            or h["geometry_sha256"] != g["geometry_sha256"]):
        raise ValueError("Invalid or stale face geometry handoff")
    if not 1 <= padding <= 32 or output.exists():
        raise ValueError("Padding 1..32 and a fresh output file required")
    faces = g["faces"]
    if not faces or any(f["id"] != i for i,f in enumerate(faces)):
        raise ValueError("Expected canonical face IDs")
    atlas = xatlas.Atlas()
    batches = []
    for part in sorted({f["part"] for f in faces}):
        vertices, keymap, indices, refs = [], {}, [], []
        for tri in g["triangles"]:
            face = faces[tri["face"]]
            if face["part"] != part:
                continue
            if tri["part"] != part or len(tri["corners"]) != 3:
                raise ValueError("Invalid triangle mapping")
            row = []
            for corner in tri["corners"]:
                key = face["vertices"][corner]
                pos = np.asarray(face["positions"][corner], dtype=np.float32)
                if pos.shape != (3,) or not np.isfinite(pos).all():
                    raise ValueError("Invalid position")
                if key not in keymap:
                    keymap[key] = len(vertices)
                    vertices.append(pos)
                elif not np.array_equal(vertices[keymap[key]], pos):
                    raise ValueError("Inconsistent vertex position")
                row.append(keymap[key])
            indices.append(row)
            refs.append((face["id"], tri["corners"]))
        if not indices:
            raise ValueError("Part without triangles")
        f = np.asarray(indices, dtype=np.uint32)
        atlas.add_mesh(np.asarray(vertices, dtype=np.float32), f)
        batches.append((f, refs))
    pack = xatlas.PackOptions()
    pack.resolution = 1024
    pack.padding = padding
    # Explicit density from surface area, so the requested resolution is a real cap.
    area=0.0
    for tri in g['triangles']:
        p=np.asarray(faces[tri['face']]['positions'],dtype=float)[tri['corners']]
        area+=float(np.linalg.norm(np.cross(p[1]-p[0],p[2]-p[0])))*0.5
    if not 0 < area or not 0.1 <= density_scale <= 1.0:
        raise ValueError('Invalid area/density scale')
    pack.texels_per_unit=float(1024*np.sqrt(0.45/area)*density_scale)
    atlas.generate(pack_options=pack)
    if atlas.atlas_count != 1 or max(atlas.width, atlas.height) > 1024:
        raise ValueError("Multiple atlases or resolution over 1024; adjust candidate")
    result = {}
    next_chart = 0
    for i,(source, refs) in enumerate(batches):
        mapping, indices, coords = atlas[i]
        indices = np.asarray(indices).reshape(-1,3)
        if indices.shape != source.shape or not np.array_equal(mapping[indices], source):
            raise ValueError("Triangle/corner identity changed; reject candidate")
        if not np.isfinite(coords).all() or coords.min() < 0 or coords.max() > 1:
            raise ValueError("Invalid atlas UV")
        # Use xatlas's actual chart IDs. Output-index connectivity can split a
        # chart along duplicated render vertices, falsely reporting zero gaps.
        atlas_ids, chart_ids = atlas.get_mesh_vertex_assignement(i)
        atlas_ids=np.asarray(atlas_ids).reshape(-1)
        chart_ids=np.asarray(chart_ids).reshape(-1)
        if len(atlas_ids)!=len(coords) or len(chart_ids)!=len(coords):
            raise ValueError("Invalid xatlas chart assignment")
        if np.any(atlas_ids!=0):
            raise ValueError("Multiple atlas assignments")
        charts = {}
        for t,(fid,corners) in enumerate(refs):
            tri_charts=chart_ids[indices[t]]
            if np.any(tri_charts!=tri_charts[0]) or int(tri_charts[0])<0:
                raise ValueError('Triangle crosses xatlas charts')
            c = int(tri_charts[0])
            if c not in charts:
                charts[c] = next_chart
                next_chart += 1
            row = result.setdefault(str(fid), {"chart":charts[c],
                "uv":[None]*len(faces[fid]["loops"]), "reason":"xatlas proposal; manual review pending"})
            if row["chart"] != charts[c]:
                raise ValueError("Original polygon split across charts")
            for j,corner in enumerate(corners):
                u,v = map(float,coords[indices[t,j]])
                # xatlas UVs are normalized by the packed width/height.
                # Place the chart in a square 1024 atlas without anisotropic stretching.
                uv = [u*atlas.width/1024,v*atlas.height/1024]
                prev = row["uv"][corner]
                if prev is not None and max(abs(a-b) for a,b in zip(prev,uv)) > 2e-6:
                    raise ValueError("Original polygon corner split")
                row["uv"][corner] = uv
    if len(result) != len(faces) or any(None in r["uv"] for r in result.values()):
        raise ValueError("Incomplete original face mapping")
    if sha(gpath) != h["face_geometry_sha256"]:
        raise ValueError("Source changed during processing")
    proposal = {"format":"SERA_PF_XATLAS_PROPOSAL_V1", "method":"XATLAS_PROPOSAL",
        "geometry_sha256":g["geometry_sha256"], "faces":result,
        "review":"pending", "resolution":[atlas.width,atlas.height],
        "padding_px_requested":padding, "density_scale":density_scale, "xatlas_version":version("xatlas"),
        "limitations":["UV orientation must be reviewed against Blender export",
                       "Actual padding, overlap, texel density and appearance not approved"]}
    with output.open("x",encoding="utf-8") as stream:
        json.dump(proposal,stream,ensure_ascii=False,indent=2,allow_nan=False)
    return proposal

if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("handoff",type=Path)
    p.add_argument("output",type=Path)
    p.add_argument("--padding",type=int,default=8)
    a=p.parse_args()
    propose(a.handoff.resolve(),a.output.resolve(),a.padding)
