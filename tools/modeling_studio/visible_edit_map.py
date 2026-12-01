"""Occlusion-aware image-region selection for Modesta authoring, not runtime rendering."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path

FORMAT = "SERA_VISIBLE_EDIT_MAP_V1"
VIEWS = ("front", "back", "left", "right", "top", "bottom", "front_3q", "back_3q")


def write(path, data):
    with Path(path).open("x", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def render_map(objects, report, scene, camera, resolution, out, view, records):
    """Use the same orthographic camera, evaluated opaque geometry and real face IDs."""
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from bpy_extras.object_utils import world_to_camera_view

    if camera.data.type != "ORTHO":
        raise ValueError("visible edit map requires orthographic camera")
    graph = bpy.context.evaluated_depsgraph_get()
    verts, polygons, labels, face_index = [], [], [None], {}
    nodes = {o.name: o for o in objects}
    # Non-editable meshes still occlude. Never assign their faces editable IDs.
    for obj in sorted((o for o in scene.objects if o.type == "MESH" and not o.hide_render),
                      key=lambda o: o.name):
        ev = obj.evaluated_get(graph)
        mesh = ev.to_mesh()
        try:
            offset = len(verts)
            verts.extend(ev.matrix_world @ v.co for v in mesh.vertices)
            meta = report.get(obj.name)
            if meta is not None:
                if len(mesh.vertices) != len(obj.data.vertices) or len(mesh.polygons) != len(obj.data.polygons):
                    raise ValueError("evaluated topology differs: " + obj.name)
                if any(tuple(p.vertices) != tuple(obj.data.polygons[p.index].vertices) for p in mesh.polygons):
                    raise ValueError("evaluated face order differs: " + obj.name)
                if any((v.co - obj.data.vertices[v.index].co).length > 1e-7 for v in mesh.vertices):
                    raise ValueError("evaluated vertex positions differ: " + obj.name)
            for p in mesh.polygons:
                polygons.append(tuple(offset+i for i in p.vertices))
                fid = meta["faces"][p.index] if meta is not None else None
                labels.append({"part": obj.name, "face": fid})
                if fid is not None:
                    face_index[(obj.name, fid)] = len(labels)-1
        finally:
            ev.to_mesh_clear()
    if not polygons:
        raise ValueError("no renderable mesh")
    tree = BVHTree.FromPolygons(verts, polygons, all_triangles=False)
    matrix = camera.matrix_world
    rotation = matrix.to_quaternion()
    origin = matrix.translation
    right = rotation @ Vector((1,0,0))
    up = rotation @ Vector((0,1,0))
    direction = rotation @ Vector((0,0,-1))
    frame = camera.data.view_frame(scene=scene)
    left, right_bound = min(v.x for v in frame), max(v.x for v in frame)
    bottom, top = min(v.y for v in frame), max(v.y for v in frame)
    width, height = right_bound-left, top-bottom
    near, far = camera.data.clip_start, camera.data.clip_end

    def cast(x, y):
        p = origin + right*(left+x/resolution*width) + up*(top-y/resolution*height)
        p += direction*near
        _, _, index, distance = tree.ray_cast(p, direction, far-near)
        return (index+1, distance+near) if index is not None else (0, None)

    # Bounded sample grid; each cell represents one center ray, not exact AA coverage.
    n = min(resolution, 512)
    step = resolution/n
    rows, counts = [], Counter()
    for y in range(n):
        row = []
        for x in range(n):
            label, _ = cast((x+.5)*step, (y+.5)*step)
            counts[label] += 1
            if row and row[-1][0] == label:
                row[-1][1] += 1
            else:
                row.append([label, 1])
        rows.append(row)

    parts = {}
    for name, meta in report.items():
        obj = nodes[name]
        data = obj.data
        incident = {v.index: set() for v in data.vertices}
        edge_incident = {}
        for p in data.polygons:
            label = face_index.get((name, meta["faces"][p.index]))
            if label is None:
                continue
            for i in p.vertices:
                incident[i].add(label)
            for a,b in p.edge_keys:
                edge_incident.setdefault(tuple(sorted((a,b))), set()).add(label)
        # Exact projected sample + ray depth, conservative at silhouettes.
        def sample(co, allowed):
            q = world_to_camera_view(scene, camera, obj.matrix_world @ co)
            x, y, z = q.x*resolution, (1-q.y)*resolution, q.z
            hit = False
            if 0 <= x < resolution and 0 <= y < resolution and near <= z <= far:
                label, depth = cast(x,y)
                hit = label in allowed and depth is not None and abs(depth-z) <= max(2e-6, abs(z)*2e-6)
            return {"xy_px": [x,y], "depth_m": z, "visible_sample": hit}
        vertex = {meta["vertices"][v.index]: sample(v.co, incident[v.index]) for v in data.vertices}
        edge = {}
        for e in data.edges:
            a,b = e.vertices
            allowed = edge_incident.get(tuple(sorted((a,b))), set())
            edge[meta["edges"][e.index]] = [sample(data.vertices[a].co.lerp(data.vertices[b].co,t), allowed)
                                            for t in (.125,.25,.5,.75,.875)]
        face = {fid: {"visible_grid_samples": counts[face_index.get((name,fid),-1)],
                       "center_px_depth": p}
                for fid,p in records[name]["face"].items()}
        inv = obj.matrix_world.inverted().to_3x3()
        parts[name] = {"vertices": vertex, "edges": edge, "faces": face,
                       "state_sha256": meta["state_sha256"],
                       "local_delta_per_pixel_x": list(inv @ (right*(width/resolution))),
                       "local_delta_per_pixel_y": list(inv @ (-up*(height/resolution)))}
    folder = out/"edit_views"
    write(folder/(view+"_visible.json"), {
        "format": FORMAT, "view": view, "resolution": resolution, "grid_size": n,
        "labels": labels, "rows_rle": rows, "parts": parts,
        "limits": "Opaque nearest surface center rays; transparent materials, AA, coincident surfaces, subpixel edges and render effects are not reproduced. Point visibility is sampled, not continuous. Screen delta holds depth constant."})


def region(root, view, box, part=None, delta=None):
    """Read only sealed evidence; report visible candidates, never execute edits."""
    from shape_hierarchy_review import checked_evidence, digest, load
    root = Path(root).resolve()
    ep = root/"quad_evidence.json"
    evidence, _ = checked_evidence(ep)
    if view not in VIEWS:
        raise ValueError("unknown view")
    name = "edit_views/"+view+"_visible.json"
    if name not in evidence["files"] or view+".png" not in evidence["files"]:
        raise ValueError("visible map or render not sealed")
    m = load(root/name)
    if m.get("format") != FORMAT or m.get("view") != view:
        raise ValueError("map identity mismatch")
    res, n = m["resolution"], m["grid_size"]
    if len(box) != 4 or not all(math.isfinite(x) for x in box):
        raise ValueError("finite image rectangle required")
    x0,y0,x1,y1 = box
    if not (0 <= x0 < x1 <= res and 0 <= y0 < y1 <= res):
        raise ValueError("region outside original image")
    if part is not None and part not in m["parts"]:
        raise ValueError("unknown editable part")
    step = res/n
    counts = Counter()
    for y,row in enumerate(m["rows_rle"]):
        if not y0 <= (y+.5)*step < y1:
            continue
        start = 0
        for label,length in row:
            for x in range(start,start+length):
                if x0 <= (x+.5)*step < x1:
                    counts[label] += 1
            start += length
    def inside(sample):
        x,y = sample["xy_px"]
        return sample["visible_sample"] and x0 <= x < x1 and y0 <= y < y1
    candidates = []
    for name,data in m["parts"].items():
        if part is not None and name != part:
            continue
        faces = [{"id": m["labels"][label]["face"], "region_grid_samples": count}
                 for label,count in counts.items()
                 if label and m["labels"][label]["part"] == name and m["labels"][label]["face"] is not None]
        verts = [{"id": k, **v} for k,v in data["vertices"].items() if inside(v)]
        edges = [{"id": k, "samples": [v for v in values if inside(v)]}
                 for k,values in data["edges"].items() if any(inside(v) for v in values)]
        if not (faces or verts or edges):
            continue
        row = {"part": name, "state_sha256": data["state_sha256"],
               "faces": sorted(faces,key=lambda r:(-r["region_grid_samples"],r["id"])),
               "vertices": verts, "edges": edges}
        if delta is not None:
            if len(delta)!=2 or not all(math.isfinite(v) for v in delta):
                raise ValueError("finite XY screen delta required")
            dx,dy = delta
            row["screen_plane_delta_local_m"] = [dx*a+dy*b for a,b in zip(
                data["local_delta_per_pixel_x"],data["local_delta_per_pixel_y"])]
        candidates.append(row)
    return {"format": "SERA_IMAGE_REPAIR_SELECTION_V1", "asset_id": evidence["asset_id"],
            "stage": evidence["stage"], "view": view, "box_px": box,
            "evidence_sha256": digest(ep), "image_sha256": evidence["files"][view+".png"],
            "map_sha256": evidence["files"][name], "sample_grid": n,
            "background_samples": counts[0],
            "noneditable_samples": sum(c for label,c in counts.items()
                                     if label and m["labels"][label]["face"] is None),
            "parts": candidates,
            "limits": "Visible candidates only; empty result may be undersampling. One view cannot infer depth or desired shape. Confirm IDs and preservation constraints with multiple views before shape_repair."}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root")
    p.add_argument("view", choices=VIEWS)
    p.add_argument("box", nargs=4, type=float, metavar="PX")
    p.add_argument("--part")
    p.add_argument("--delta-px", nargs=2, type=float)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    write(a.out, region(a.root,a.view,a.box,a.part,a.delta_px))


if __name__ == "__main__":
    main()
