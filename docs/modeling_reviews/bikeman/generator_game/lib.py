"""形状生成ヘルパー。座標は (X=左が+, F=前方, Z=上) で書き、Blender座標 (X,-F,Z) に変換する。"""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion

def V(x, f, z): return Vector((x, -f, z))
def U(p): return Vector((p.x, -p.y, p.z))          # Blender -> (X,F,Z)

PARTS = []      # dict(name,mesh,mat,side,weights)
SMOOTH_DEG = 38

def lerp(a, b, t): return a + (b - a) * t

def interp(x, xs, ys): return float(np.interp(x, xs, ys))

def add(name, verts, faces, mat, bone, side='C', bevel=0.012, seg=2, thick=0, limit=32,
        wfn=None, face_mats=None, out=None, smooth=36):
    """verts: Blender座標Vector列。bone: 剛体で付ける骨名 / wfn: 頂点->重み。
    thick>0 なら out 方向を表とする板として厚みを付ける。"""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    mats = [mat] if not face_mats else sorted(set(face_mats))
    bm = bmesh.new(); bm.from_mesh(me)
    if face_mats:
        bm.faces.ensure_lookup_table()
        for i, f in enumerate(bm.faces): f.material_index = mats.index(face_mats[i])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if thick:
        bm.normal_update()
        s = sum((f.normal.dot(out(f.calc_center_median()) if callable(out) else out)) * f.calc_area() for f in bm.faces)
        if s < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    if thick:
        m = ob.modifiers.new('s', 'SOLIDIFY'); m.thickness = thick; m.offset = -1; m.use_even_offset = True; m.thickness_clamp = 1.0
    if bevel:
        m = ob.modifiers.new('b', 'BEVEL'); m.width = bevel; m.segments = seg; m.limit_method = 'ANGLE'
        m.angle_limit = math.radians(limit); m.use_clamp_overlap = True
    dg = bpy.context.evaluated_depsgraph_get()
    ev = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    co = np.array([v.co for v in ev.vertices]).reshape(-1, 3)
    fs = [tuple(p.vertices) for p in ev.polygons]
    fm = [mats[min(p.material_index, len(mats) - 1)] for p in ev.polygons]
    bpy.data.meshes.remove(ev)
    if wfn: w = [wfn(U(Vector(c))) for c in co]
    else: w = [{bone: 1.0}] * len(co)
    PARTS.append(dict(name=name, co=co, faces=fs, mats=fm, side=side, w=w, smooth=smooth))
    return PARTS[-1]

# ---- 基本形 ----
def basis(axis, hint=Vector((0, 0, 1))):
    a = axis.normalized()
    if abs(a.dot(hint)) > .97: hint = Vector((1, 0, 0))
    x = hint.cross(a).normalized(); y = a.cross(x).normalized()
    return a, x, y

def lathe(name, c, axis, prof, mat, bone, side='C', n=24, bevel=0, **k):
    """prof: (r,h) 列。axis方向がh。"""
    a, x, y = basis(axis); vs = []; fs = []; rows = []
    for r, h in prof:
        if r < 1e-6: rows.append([len(vs)]); vs.append(c + a * h)
        else:
            rows.append(list(range(len(vs), len(vs) + n)))
            for i in range(n):
                t = 2 * math.pi * i / n; vs.append(c + a * h + (x * math.cos(t) + y * math.sin(t)) * r)
    for p, q in zip(rows, rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(p) == 1 and len(q) == 1: continue
            if len(p) == 1: fs.append((p[0], q[i], q[j]))
            elif len(q) == 1: fs.append((p[i], q[0], p[j]))
            else: fs.append((p[i], q[i], q[j], p[j]))
    if len(rows[0]) > 1: fs.append(tuple(rows[0]))
    if len(rows[-1]) > 1: fs.append(tuple(rows[-1]))
    k.setdefault('smooth', 42); return add(name, vs, fs, mat, bone, side, bevel=bevel, **k)

def ball(name, c, r, mat, bone, side='C', n=16, m=8, sx=1, axis=Vector((0, 0, 1)), **k):
    prof = [(r * math.sin(math.pi * i / m), -r * sx * math.cos(math.pi * i / m)) for i in range(m + 1)]
    prof[0] = (0, prof[0][1]); prof[-1] = (0, prof[-1][1])
    return lathe(name, c, axis, prof, mat, bone, side, n, **k)

def cyl(name, c, axis, r, h, mat, bone, side='C', n=16, bev=.012, **k):
    b = min(bev, r * .45, h * .45)
    return lathe(name, c, axis, [(0, -h), (r - b, -h), (r, -h + b), (r, h - b), (r - b, h), (0, h)], mat, bone, side, n, **k)

def catmull(pts, n):
    P = [pts[0] * 2 - pts[1]] + list(pts) + [pts[-1] * 2 - pts[-2]]; out = []
    segs = len(pts) - 1
    for k in range(n + 1):
        s = k / n * segs; i = min(int(s), segs - 1); t = s - i
        a, b, c, d = P[i:i + 4]
        out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out

def tube(name, pts, rad, mat, bone=None, side='C', n=8, m=8, wfn=None, flat=1.0, bevel=0, straight=False, **k):
    """rad: 数値 or f(t)。両端は丸めて閉じる。"""
    path = pts if straight else catmull(pts, m)
    L = len(path); rf = rad if callable(rad) else (lambda t: rad)
    vs = []; fs = []; rows = []
    t0 = (path[1] - path[0]).normalized(); _, x, y = basis(t0)
    for i, p in enumerate(path):
        t = (path[min(i + 1, L - 1)] - path[max(i - 1, 0)]).normalized()
        q = t0.rotation_difference(t); x = q @ x; y = q @ y; t0 = t
        r = rf(i / (L - 1)); row = []
        for j in range(n):
            a = 2 * math.pi * j / n; row.append(len(vs)); vs.append(p + (x * math.cos(a) + y * math.sin(a) * flat) * r)
        rows.append(row)
    for p, q in zip(rows, rows[1:]):
        for i in range(n): j = (i + 1) % n; fs.append((p[i], q[i], q[j], p[j]))
    for row, p, d in ((rows[0], path[0], path[0] - path[1]), (rows[-1], path[-1], path[-1] - path[-2])):
        r = rf(0 if row is rows[0] else 1); c = len(vs); vs.append(p + d.normalized() * r * .5)
        for i in range(n): fs.append((row[i], row[(i + 1) % n], c))
    k.setdefault('smooth', 64); return add(name, vs, fs, mat, bone, side, bevel=bevel, wfn=wfn, **k)

def spindle(r, e=.35):
    """両端が細く中央が太い筋状ケーブルの半径"""
    return lambda t: r * (e + (1 - e) * math.sin(math.pi * min(max(t, 0), 1)) ** .6)

def sring(c, ax, ay, a, b, n=16, p=2.0, rot=0):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n + rot; ct, st = math.cos(t), math.sin(t)
        out.append(c + ax * (a * math.copysign(abs(ct) ** (2 / p), ct)) + ay * (b * math.copysign(abs(st) ** (2 / p), st)))
    return out

def loft(name, rings, mat, bone, side='C', cap=True, **k):
    n = len(rings[0]); vs = [v for r in rings for v in r]; fs = []
    for i in range(len(rings) - 1):
        for j in range(n):
            q = (j + 1) % n; fs.append((i * n + j, (i + 1) * n + j, (i + 1) * n + q, i * n + q))
    if cap:
        fs.append(tuple(range(n))); fs.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    return add(name, vs, fs, mat, bone, side, **k)

def prism(name, outline, o, ux, uy, uz, t, mat, bone, side='C', t2=None, **k):
    """outline(2D)を uz方向 ±t に押し出す。tは数値かf(u,v)。"""
    tf = t if callable(t) else (lambda a, b: t)
    tb = (t2 if callable(t2) else (lambda a, b: t2)) if t2 is not None else (lambda a, b: -tf(a, b))
    n = len(outline); vs = [o + ux * a + uy * b + uz * tf(a, b) for a, b in outline] + [o + ux * a + uy * b + uz * tb(a, b) for a, b in outline]
    fs = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return add(name, vs, fs, mat, bone, side, **k)

def box(name, c, sx, sf, sz, mat, bone, side='C', taper=1.0, **k):
    """中心cに半径sx,sf,szの箱。taperは上面の縮小率"""
    vs = []
    for z, s in ((-sz, 1), (sz, taper)):
        for x, f in ((-1, -1), (1, -1), (1, 1), (-1, 1)): vs.append(c + V(x * sx * s, f * sf * s, z))
    return add(name, vs, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat, bone, side, **k)

def sym(half):
    """X>=0 の点リスト(中央含む)を左右対称の閉じた輪に"""
    return half + [Vector((-p.x, p.y, p.z)) for p in reversed(half) if abs(p.x) > 1e-6]
