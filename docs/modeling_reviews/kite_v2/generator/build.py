import sys, os, json, math, struct; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, time
T0 = time.time()
def lap(m): print('LAP %-8s %.1fs' % (m, time.time() - T0))
from mathutils import Matrix as M, Vector as V
bpy.ops.wm.read_factory_settings(use_empty=True)
import meshkit
H = 3.6; U = H / 578.0                       # 全高3.6m (現行KITEと同程度)
COL = dict(Armor=((.68, .662, .682), .36, .32), ArmorShade=((.50, .482, .508), .36, .32), Frame=((.036, .040, .056), .38, .57), FrameMid=((.105, .116, .146), .30, .62), Photon=((.10, .16, .22), .2, 0), Halo=((.04, .10, .20), .24, 0), Line=((.20, .19, .21), .8, 0))
for n in meshkit.MATS:
    m = bpy.data.materials.new(n); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); c, r, mt = COL[n]
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = mt
    if n == 'Photon': b.inputs['Emission Color'].default_value = (.52, .80, 1, 1); b.inputs['Emission Strength'].default_value = 1.0
    if n == 'Halo': b.inputs['Emission Color'].default_value = (.16, .44, .92, 1); b.inputs['Emission Strength'].default_value = 1.0
    m.use_backface_culling = True; m.diffuse_color = (*c, 1)
import rig, clips
sc = bpy.context.scene; sc.render.fps = 30
root = bpy.data.objects.new('KITE', None); sc.collection.objects.link(root)
def untwist(me):
    """ねじれた四角面は、三角形にした時に片方が裏返らない対角線で先に割っておく"""
    bm = bmesh.new(); bm.from_mesh(me); bad = []
    nr = lambda a, b, c: (b - a).cross(c - a)
    for f in bm.faces:
        if len(f.verts) != 4: continue
        c = [v.co for v in f.verts]; f.normal_update(); k = f.normal
        if min(nr(c[0], c[1], c[2]).dot(k), nr(c[0], c[2], c[3]).dot(k), nr(c[1], c[2], c[3]).dot(k), nr(c[1], c[3], c[0]).dot(k)) < 0: bad.append(f)
    for f in bad:
        v = list(f.verts); c = [x.co for x in v]; m = f.material_index
        q = lambda i: nr(c[i], c[(i + 1) % 4], c[(i + 2) % 4]).normalized().dot(nr(c[i], c[(i + 2) % 4], c[(i + 3) % 4]).normalized())
        i = max((0, 1), key=q); bmesh.utils.face_split(f, v[i], v[i + 2])
    if bad: bm.to_mesh(me)
    bm.free(); return len(bad)
ob, stats = {}, {}
for n in rig.ORDER:
    pr = rig.PART[n]; me = pr[0].obj(U, pr[1]) if pr else None
    if me:
        me.name = n
        untwist(me); me.polygons.foreach_set('use_smooth', [False] * len(me.polygons)); me.update()      # SERA_FLAT_SHADING_V1: 実面法線のフラット
        # 使っていない材質枠を外す
        used = sorted({p.material_index for p in me.polygons}); mp = {a: i for i, a in enumerate(used)}
        ix = [mp[p.material_index] for p in me.polygons]; ms = [me.materials[i] for i in used]; me.materials.clear(); [me.materials.append(x) for x in ms]
        me.polygons.foreach_set('material_index', ix); me.update()
        q = [len(p.vertices) for p in me.polygons]; stats[n] = dict(quads=q.count(4), tris3=q.count(3), ngon=sum(k > 4 for k in q), tris=sum(k - 2 for k in q))
    o = bpy.data.objects.new(n, me); sc.collection.objects.link(o); o.parent = ob[rig.PARENT[n]] if rig.PARENT[n] else root; ob[n] = o; o.rotation_mode = 'QUATERNION'
def put(n, L, prev=None):
    p, r = L[n]; r, s = rig.split(r); q = r.to_quaternion()
    if prev is not None and q.dot(prev) < 0: q.negate()
    ob[n].location = p * U; ob[n].rotation_quaternion = q; ob[n].scale = (s,) * 3; return q
for n in rig.ORDER: put(n, rig.HL)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out'); os.makedirs(out, exist_ok=True)
glb = out + '/KITE_v2.glb'
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', export_yup=True, export_animations=False, export_apply=False, export_normals=True, export_tangents=False, export_texcoords=False, export_materials='EXPORT', export_skins=False, export_morph=False)
lap('gltf')
# ---- 動作: 姿勢データからGLBと.blendの両方へ書く(同じ値)
info, clipdata = [], []
def series(frames):
    D = {}
    for n in rig.ORDER:
        P, Qs, Z, prev = [], [], [], None
        for L in frames:
            p, r = L[n]; r, s = rig.split(r); q = r.to_quaternion(); Z.append(V((s, s, s)))
            if prev is not None and q.dot(prev) < 0: q.negate()
            prev = q; P.append(p * U); Qs.append(q)
        D[n] = (P[:1] if all((x - P[0]).length < 1e-6 for x in P) else P, Qs[:1] if all(abs(x.dot(Qs[0])) > 1 - 1e-10 for x in Qs) else Qs, (Z[:1] if all(abs(x.x - Z[0].x) < 1e-7 for x in Z) else Z) if n in rig.SCALED else None)
    return D
only = os.environ.get('CLIPS')
for name, fr, loop in clips.all_clips():
    if only and name not in only.split(','): continue
    clipdata.append((name, len(fr), series(fr))); info.append(dict(name=name, frames=len(fr), seconds=round((len(fr) - 1) / 30, 3), loop=loop))
def add_glb_clips():
    b = open(glb, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = bytearray(b[28 + n:])
    ix = {k['name']: i for i, k in enumerate(j['nodes'])}
    def acc(vals, typ, mm=False):
        w = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[typ]
        while len(bin_) % 4: bin_.append(0)
        d = struct.pack('<%df' % len(vals), *vals); j['bufferViews'].append(dict(buffer=0, byteOffset=len(bin_), byteLength=len(d))); bin_.extend(d)
        a = dict(bufferView=len(j['bufferViews']) - 1, componentType=5126, count=len(vals) // w, type=typ)
        if mm: a['min'], a['max'] = [struct.unpack('<f', struct.pack('<f', f(vals)))[0] for f in (min,)], [struct.unpack('<f', struct.pack('<f', f(vals)))[0] for f in (max,)]
        j['accessors'].append(a); return len(j['accessors']) - 1
    j['animations'] = []
    for name, nf, D in clipdata:
        t = acc([f / 30 for f in range(nf)], 'SCALAR', True); t1 = acc([0.], 'SCALAR', True); S_, C = [], []
        for k, (P, Q, Z) in D.items():
            for path, A, typ, f in (('translation', P, 'VEC3', lambda v: (v.x, v.z, -v.y)), ('rotation', Q, 'VEC4', lambda q: (q.x, q.z, -q.y, q.w)), ('scale', Z, 'VEC3', tuple)):
                if A is None: continue
                S_.append(dict(input=t if len(A) > 1 else t1, output=acc([x for v in A for x in f(v)], typ), interpolation='LINEAR')); C.append(dict(sampler=len(S_) - 1, target=dict(node=ix[k], path=path)))
        loop = next(q['loop'] for q in info if q['name'] == name)
        j['animations'].append(dict(name=name + ('-loop' if loop else ''), samplers=S_, channels=C))
    while len(bin_) % 4: bin_.append(0)
    j['buffers'][0]['byteLength'] = len(bin_); J = json.dumps(j, separators=(',', ':')).encode(); J += b' ' * (-len(J) % 4)
    open(glb, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(J) + len(bin_)) + struct.pack('<I4s', len(J), b'JSON') + J + struct.pack('<I4s', len(bin_), b'BIN\0') + bin_)
add_glb_clips(); lap('clips')
for name, nf, D in clipdata:
    for n, (P, Q, Z) in D.items():
        o = ob[n]; ad = o.animation_data_create(); a = bpy.data.actions.new(f'{name}|{n}'); ad.action = a
        for path, A in (('location', P), ('rotation_quaternion', Q), ('scale', Z)):
            if A is None: continue
            K = range(nf) if len(A) > 1 else (0,)
            for i in range(len(A[0])):
                fc = a.fcurve_ensure_for_datablock(o, path, index=i); kp = fc.keyframe_points; kp.add(len(K))
                kp.foreach_set('co', [x for f in K for x in (f, A[f][i])]); kp.foreach_set('interpolation', [1] * len(K)); fc.update()
        sl = ad.action_slot; ad.action = None; tr = ad.nla_tracks.new(); tr.name = name; st = tr.strips.new(name, 0, a); st.name = name; st.action_slot = sl; tr.mute = name != 'Idle'
for n in rig.ORDER: put(n, rig.HL)
sc.frame_end = 72
bpy.ops.wm.save_as_mainfile(filepath=out + '/KITE_v2.blend', compress=True)
if os.path.exists(out + '/KITE_v2.blend1'): os.remove(out + '/KITE_v2.blend1')
tot = {k: sum(s[k] for s in stats.values()) for k in ('quads', 'tris3', 'ngon', 'tris')}
json.dump(dict(unit_m=U, height_m=H, total=tot, parts=stats, clips=info), open(out + '/report.json', 'w'), ensure_ascii=False, indent=1)
print('TOTAL', tot, 'nodes', len(rig.ORDER), 'clips', info)
lap('save')
