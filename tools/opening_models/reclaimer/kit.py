"""Small hard-surface kit on Blender's bmesh. Game axes: +Y up, front = -Z, metres.
Every part is built in model space at the rest pose; writer() moves it to its joint."""
import bpy, bmesh, math, json, struct
import numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler
from collections import defaultdict

V = Vector
PARTS = defaultdict(list)      # (joint, material) -> [(verts, tris, normals)]
JOINT = {}                     # joint -> world Matrix (rest)

def _emit(bm, joint, mat, smooth=0.0, m=None):
    """smooth: angle in degrees below which neighbouring faces share normals."""
    if m is not None: bm.transform(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    lim = math.cos(math.radians(smooth)) if smooth else 2.0
    fn = {f.index: f.normal.copy() for f in bm.faces}
    bm.faces.index_update()
    fn = [f.normal.copy() for f in bm.faces]
    area = [f.calc_area() for f in bm.faces]
    tris = bm.calc_loop_triangles()
    vs, ns = [], []
    for t in tris:
        f = t[0].face
        for l in t:
            n = fn[f.index]
            if smooth:
                acc = V((0,0,0))
                for g in l.vert.link_faces:
                    if fn[g.index].dot(n) >= lim: acc += fn[g.index]*area[g.index]
                if acc.length > 1e-9: n = acc.normalized()
            vs.append(tuple(l.vert.co)); ns.append(tuple(n))
    PARTS[(joint, mat)].append((np.array(vs, np.float32), np.array(ns, np.float32)))
    bm.free()

def _bevel(bm, w, ang=30, seg=1, edges=None):
    if w <= 0: return
    bm.normal_update()
    es = edges if edges is not None else [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(ang)]
    bmesh.ops.bevel(bm, geom=es, offset=w, segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)

def rot(rx=0, ry=0, rz=0): return Euler((rx, ry, rz), 'YXZ').to_matrix().to_4x4()

def box(joint, mat, c, s, r=(0,0,0), bevel=.02, taper=None, seg=1):
    """taper=(axis, factor_u, factor_v): scale the +axis end."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.)
    for v in bm.verts:
        v.co = V((v.co.x*s[0], v.co.y*s[1], v.co.z*s[2]))
    if taper:
        a, fu, fv = taper; o = [i for i in range(3) if i != abs(a)%3]
        sg = 1 if a >= 0 else -1
        for v in bm.verts:
            if v.co[abs(a)%3]*sg > 0: v.co[o[0]] *= fu; v.co[o[1]] *= fv
    _bevel(bm, min(bevel, min(s)*.45), seg=seg)
    _emit(bm, joint, mat, 0, Matrix.Translation(V(c)) @ rot(*r))

def prism(joint, mat, prof, x0, x1, bevel=.03, shear=None, seg=1, axis='x', smooth=0, warp=None):
    """Extrude a closed profile. axis x: (z,y) points; axis z: (x,y); axis y: (x,z)."""
    bm = bmesh.new(); rings = []
    for x in (x0, x1):
        ring = []
        for a, b in prof:
            p = {'x': (x, b, a), 'z': (a, b, x), 'y': (a, x, b)}[axis]
            ring.append(bm.verts.new(p))
        rings.append(ring)
    n = len(prof)
    bm.faces.new(rings[0]); bm.faces.new(rings[1][::-1])
    for i in range(n):
        bm.faces.new((rings[0][i], rings[1][i], rings[1][(i+1)%n], rings[0][(i+1)%n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _bevel(bm, bevel, 18, seg)
    if warp:
        for v in bm.verts: v.co = V(warp(*v.co))
    _emit(bm, joint, mat, smooth)

def cyl(joint, mat, p, q, r0, r1=None, n=12, bevel=0., smooth=40, phase=0., cap=True):
    p, q = V(p), V(q); d = q-p; r1 = r0 if r1 is None else r1
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, segments=n, radius1=r0, radius2=r1, depth=d.length)
    if bevel:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and max(len(f.verts) for f in e.link_faces) > 4]
        _bevel(bm, bevel, edges=es)
    m = Matrix.Translation((p+q)/2) @ d.to_track_quat('Z', 'X').to_matrix().to_4x4() @ Matrix.Rotation(phase, 4, 'Z')
    _emit(bm, joint, mat, smooth, m)

def star(joint, mat, c, axis, outline, th, bevel=.0):
    """Flat plate from a 2D outline, normal = axis ('x')."""
    bm = bmesh.new(); a = []; b = []
    for u, v in outline:
        a.append(bm.verts.new((c[0]-th/2, c[1]+v, c[2]+u))); b.append(bm.verts.new((c[0]+th/2, c[1]+v, c[2]+u)))
    n = len(a); bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(n): bm.faces.new((a[i], b[i], b[(i+1)%n], a[(i+1)%n]))
    _bevel(bm, bevel)
    _emit(bm, joint, mat, 0)

def frame_to(p, q, up=(0,1,0)):
    """Matrix whose local Z runs p->q, local Y near up."""
    p, q = V(p), V(q); z = (q-p).normalized(); y = V(up); y = (y-z*y.dot(z)).normalized(); x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4(); m.translation = p
    return m

def beam(joint, mat, p, q, a, b, up=(0,1,0), cut=.25, bevel=.015, t0=0., t1=1.):
    """Lofted beam with chamfered section. a,b = (width,height) at p and q."""
    p, q = V(p), V(q); L = (q-p).length; bm = bmesh.new(); rings = []
    for t in (t0, t1):
        w = a[0]+(b[0]-a[0])*t; h = a[1]+(b[1]-a[1])*t; c = min(w, h)*cut
        pts = [(-w/2+c, -h/2), (w/2-c, -h/2), (w/2, -h/2+c), (w/2, h/2-c), (w/2-c, h/2), (-w/2+c, h/2), (-w/2, h/2-c), (-w/2, -h/2+c)] if c > 1e-4 else [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]
        rings.append([bm.verts.new((x, y, L*t)) for x, y in pts])
    n = len(rings[0]); bm.faces.new(rings[0][::-1]); bm.faces.new(rings[1])
    for i in range(n): bm.faces.new((rings[0][i], rings[0][(i+1)%n], rings[1][(i+1)%n], rings[1][i]))
    if bevel: _bevel(bm, bevel, 50)
    _emit(bm, joint, mat, 0, frame_to(p, q, up))

def inplate(joint, mat, prof, m, th, bevel=.015, y0=None):
    """Profile (a,b) in the local XY plane of matrix m, thickness along local Z."""
    bm = bmesh.new(); r = []
    for z in (-th/2, th/2): r.append([bm.verts.new((a, b, z)) for a, b in prof])
    n = len(prof); bm.faces.new(r[0][::-1]); bm.faces.new(r[1])
    for i in range(n): bm.faces.new((r[0][i], r[0][(i+1)%n], r[1][(i+1)%n], r[1][i]))
    _bevel(bm, bevel, 18)
    _emit(bm, joint, mat, 0, m)

def tube(joint, mat, pts, r, n=6, smooth=60):
    pts = [V(p) for p in pts]; bm = bmesh.new(); rings = []
    side = None
    for i, p in enumerate(pts):
        d = ((pts[min(i+1, len(pts)-1)]-p).normalized() + (p-pts[max(i-1, 0)]).normalized()).normalized()
        if side is None:
            side = d.cross(V((0,1,0)) if abs(d.y) < .9 else V((1,0,0))).normalized()
        else: side = (side-d*side.dot(d)).normalized()
        up = side.cross(d)
        rings.append([bm.verts.new(p+side*math.cos(2*math.pi*k/n)*r+up*math.sin(2*math.pi*k/n)*r) for k in range(n)])
    bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1])
    for a, b in zip(rings, rings[1:]):
        for k in range(n): bm.faces.new((a[k], b[k], b[(k+1)%n], a[(k+1)%n]))
    _emit(bm, joint, mat, smooth)

def mirror(fn):
    for s in (-1., 1.): fn(s)

def raw(joint, mat, verts, tris, m=None):
    """Keep an existing triangle set (already in model space)."""
    v = np.asarray(verts, np.float32); t = np.asarray(tris).reshape(-1, 3)
    p = v[t]; n = np.cross(p[:,1]-p[:,0], p[:,2]-p[:,0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    PARTS[(joint, mat)].append((p.reshape(-1, 3).astype(np.float32), np.repeat(n, 3, 0).astype(np.float32)))

def write(path, nodes, materials, name='Reclaimer'):
    """nodes: list of (name, parent, local Matrix). Output matches the game's loader:
    one node per joint, one mesh per joint and paint, POSITION + NORMAL + indices."""
    idx = {n[0]: i for i, n in enumerate(nodes)}
    world = {}
    J = {'asset': {'generator': 'SERA opening model builder (Blender bmesh)', 'version': '2.0'},
         'extensionsUsed': ['KHR_materials_emissive_strength'], 'scene': 0, 'scenes': [{'name': 'Scene', 'nodes': [idx[name]]}],
         'nodes': [], 'materials': materials, 'meshes': [], 'accessors': [], 'bufferViews': [], 'buffers': []}
    mi = {m['name']: i for i, m in enumerate(materials)}
    blob = bytearray(); total = 0
    for n, parent, m in nodes:
        world[n] = (world[parent] @ m) if parent else m.copy()
        d = {'name': n}
        t = m.to_translation()
        if t.length > 0: d['translation'] = [float(x) for x in t]
        J['nodes'].append(d)
        if parent: J['nodes'][idx[parent]].setdefault('children', []).append(idx[n])
    def view(arr, target, kind, comp):
        while len(blob) % 4: blob.append(0)
        J['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': arr.nbytes, 'target': target})
        blob.extend(arr.tobytes())
        a = {'bufferView': len(J['bufferViews'])-1, 'componentType': comp, 'count': len(arr), 'type': kind}
        if kind == 'VEC3' and target == 34962:
            a['min'] = [float(x) for x in arr.min(0)]; a['max'] = [float(x) for x in arr.max(0)]
        J['accessors'].append(a); return len(J['accessors'])-1
    per = {}
    for (joint, mat), chunks in sorted(PARTS.items()):
        inv = world[joint].inverted()
        v = np.concatenate([c[0] for c in chunks]).astype(np.float64); nr = np.concatenate([c[1] for c in chunks]).astype(np.float64)
        R = np.array(inv.to_3x3()); T = np.array(inv.to_translation())
        v = v@R.T+T; nr = nr@R.T
        key = np.round(np.concatenate([v*20000, nr*400], 1)).astype(np.int64)
        u, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
        order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order))
        pos = v[first[order]].astype(np.float32); nor = nr[first[order]]; nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        ind = rank[back.reshape(-1)].reshape(-1, 3)
        ok = (ind[:,0] != ind[:,1]) & (ind[:,1] != ind[:,2]) & (ind[:,0] != ind[:,2]); ind = ind[ok].reshape(-1).astype(np.uint16 if len(pos) < 65535 else np.uint32)
        p = {'attributes': {'POSITION': view(pos, 34962, 'VEC3', 5126), 'NORMAL': view(nor.astype(np.float32), 34962, 'VEC3', 5126)},
             'indices': view(ind, 34963, 'SCALAR', 5123 if ind.dtype == np.uint16 else 5125), 'material': mi[mat]}
        J['meshes'].append({'name': f'{joint}_{mat}', 'primitives': [p]})
        J['nodes'].append({'name': f'{joint}_{mat}_export', 'mesh': len(J['meshes'])-1})
        J['nodes'][idx[joint]].setdefault('children', []).append(len(J['nodes'])-1)
        total += len(ind)//3; per[joint] = per.get(joint, 0)+len(ind)//3
    while len(blob) % 4: blob.append(0)
    J['buffers'] = [{'byteLength': len(blob)}]
    js = json.dumps(J, separators=(',', ':')).encode(); js += b' '*(-len(js) % 4)
    out = struct.pack('<4sII', b'glTF', 2, 12+8+len(js)+8+len(blob))+struct.pack('<I4s', len(js), b'JSON')+js+struct.pack('<I4s', len(blob), b'BIN\0')+bytes(blob)
    open(path, 'wb').write(out)
    return total, per, len(out)

def load_glb(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); bn = b[28+n:]
    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a['componentType']]; k = {'SCALAR': 1, 'VEC3': 3, 'VEC2': 2, 'VEC4': 4}[a['type']]
        o = bv.get('byteOffset', 0)+a.get('byteOffset', 0)
        return np.frombuffer(bn, dt, a['count']*k, o).reshape(-1, k) if k > 1 else np.frombuffer(bn, dt, a['count'], o)
    return j, acc
