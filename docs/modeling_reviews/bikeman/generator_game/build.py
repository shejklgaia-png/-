"""python build.py [--bake]   -> ../SeraBoss.glb, ../SeraBoss.blend, ../SeraBoss_joints.json"""
import sys, os, time, json, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.chdir(os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True)
import warnings; warnings.filterwarnings('ignore')
import lib, lod; lod.install()
import model, rig
T0 = time.time(); OUT = os.path.abspath('..'); TEX = os.path.join(OUT, 'SeraBoss_detail.png')
MATS = ['Armor_White', 'Armor_Grey', 'Metal_Dark', 'Cable_Dark', 'Core_Orange']
COL = {'Armor_White': (.72, .70, .685), 'Armor_Grey': (.30, .30, .305), 'Metal_Dark': (.095, .095, .10), 'Cable_Dark': (.070, .069, .070), 'Core_Orange': (.52, .17, .045)}
MR = {'Armor_White': (.05, .48), 'Armor_Grey': (.25, .45), 'Metal_Dark': (.45, .42), 'Cable_Dark': (.10, .55), 'Core_Orange': (.3, .35)}
P = model.build_all(); assert sum((len(f) - 2) * (2 if p['side'] == 'L' else 1) for p in P for f in p['faces']) <= 20000

def merge(parts, mirror=False):
    co, fs, mi, w, sm, off = [], [], [], [], [], 0
    for p in parts:
        c = p['co'] * np.array([-1, 1, 1]) if mirror else p['co']; co.append(c)
        fs += [tuple(v + off for v in (reversed(f) if mirror else f)) for f in p['faces']]; mi += [MATS.index(m) for m in p['mats']]
        sm += [p['smooth']] * len(p['faces'])
        w += [{(k[:-2] + '_R' if mirror and k.endswith('_L') else k): v for k, v in d.items()} for d in p['w']]; off += len(c)
    return np.concatenate(co), fs, mi, w, sm

def mk(name, co, fs, mi, sm, uv=None, mats=()):
    me = bpy.data.meshes.new(name); me.from_pydata(co.tolist(), [], fs); me.polygons.foreach_set('material_index', mi)
    for m in mats: me.materials.append(m)
    if uv is not None: me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(uv, 'f').ravel())
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    for f in bm.faces: f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and math.degrees(e.calc_face_angle(3.14)) < min(sm[f.index] for f in e.link_faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob

LC = P; LL = [p for p in P if p['side'] == 'L']
co, fs, mi, w, sm = merge(LC)
# ---- UV (左右で共有) ----
UVF = os.path.join(OUT, 'src', 'uv.npy'); sig = np.array([len(co), len(fs), float(np.abs(co).sum())])
nl = sum(len(f) for f in fs); uv = None
if os.path.exists(UVF) and '--bake' not in sys.argv:
    d = np.load(UVF, allow_pickle=True).item()
    if np.allclose(d['sig'], sig): uv = d['uv']
if uv is None:
    from preview import scene_setup
    tmp = mk('bake', co, fs, mi, sm); bpy.context.view_layer.objects.active = tmp; tmp.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0012, area_weight=.3)
    bpy.ops.object.mode_set(mode='OBJECT'); uv = np.zeros(nl * 2, 'f'); tmp.data.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    print('uv', round(time.time() - T0, 1))
    c2, f2, m2, w2, s2 = merge(LL, True); occ = mk('occ', c2, f2, m2, s2)
    sc = scene_setup((64, 64), 1); sc.cycles.samples = 20; sc.cycles.use_denoising = False
    img = bpy.data.images.new('detail', 2048, 2048, alpha=False, float_buffer=False); img.colorspace_settings.name = 'sRGB'
    for i, n in enumerate(MATS):
        m = bpy.data.materials.new('b_' + n); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new
        ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = .55
        ao2 = N('ShaderNodeAmbientOcclusion'); ao2.samples = 6; ao2.inputs['Distance'].default_value = .06
        def math_(op, a, b=None, cl=False):
            q = N('ShaderNodeMath'); q.operation = op; q.use_clamp = cl
            for j, v in enumerate((a, b)):
                if v is None: continue
                if isinstance(v, (int, float)): q.inputs[j].default_value = v
                else: L(v, q.inputs[j])
            return q.outputs[0]
        armor = n in ('Armor_White', 'Armor_Grey', 'Metal_Dark')
        a = math_('MULTIPLY_ADD', math_('POWER', ao.outputs['AO'], 1.25), .72); a.node.inputs[2].default_value = .28
        b = math_('MULTIPLY_ADD', math_('POWER', ao2.outputs['AO'], 1.5), .45); b.node.inputs[2].default_value = .55
        v = math_('MULTIPLY', a, b)
        if armor:                                         # 稜線に細い墨線(原画の線画の印象)
            bv = N('ShaderNodeBevel'); bv.samples = 6; bv.inputs['Radius'].default_value = .011; ge = N('ShaderNodeNewGeometry')
            dt = N('ShaderNodeVectorMath'); dt.operation = 'DOT_PRODUCT'; L(bv.outputs[0], dt.inputs[0]); L(ge.outputs['Normal'], dt.inputs[1])
            e = math_('MULTIPLY', math_('SUBTRACT', .985, dt.outputs['Value'], True), 7.0, True)
            v = math_('MULTIPLY', v, math_('SUBTRACT', 1.0, math_('MULTIPLY', e, .55 if n == 'Armor_White' else .38)))
        tc = N('ShaderNodeTexCoord'); no = N('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = 2.6; no.inputs['Detail'].default_value = 5; L(tc.outputs['Object'], no.inputs['Vector'])
        v = math_('MULTIPLY', v, math_('MULTIPLY_ADD', no.outputs[0], .16)); v.node.inputs[1].links[0].from_node.inputs[2].default_value = .92
        em = N('ShaderNodeEmission'); L(v, em.inputs[0]); o = N('ShaderNodeOutputMaterial'); L(em.outputs[0], o.inputs[0])
        t = N('ShaderNodeTexImage'); t.image = img; nt.nodes.active = t; tmp.data.materials.append(m); occ.data.materials.append(m)
    bpy.ops.object.select_all(action='DESELECT'); tmp.select_set(True); bpy.context.view_layer.objects.active = tmp
    bpy.ops.object.bake(type='EMIT', margin=6, use_clear=True)
    img.filepath_raw = TEX; img.file_format = 'PNG'; img.save(); print('bake', round(time.time() - T0, 1))
    np.save(UVF, dict(sig=sig, uv=uv), allow_pickle=True)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for m in list(bpy.data.materials): bpy.data.materials.remove(m)
    bpy.data.images.remove(img)

# ---- 全高を8mに ----
rig.SCALE = 0.8943544184388271                     # 原本と同じ倍率
for p in P: p['co'] = p['co'] * rig.SCALE

# ---- 材質: 色(係数) x 共有の陰影テクスチャ。色だけ替えれば塗装変更できる ----
img = bpy.data.images.load(TEX); img.name = 'SeraBoss_detail'; mats = []
for n in MATS:
    m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'
    mx.inputs[0].default_value = 1; nt.links.new(t.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = (*COL[n], 1); nt.links.new(mx.outputs[2], b.inputs['Base Color'])
    b.inputs['Metallic'].default_value, b.inputs['Roughness'].default_value = MR[n]; m.diffuse_color = (*COL[n], 1)
    if n == 'Core_Orange': b.inputs['Emission Color'].default_value = (.8, .22, .04, 1); b.inputs['Emission Strength'].default_value = .22
    m.use_backface_culling = True; mats.append(m)

# ---- 部位ごとのメッシュ(部位破壊や非表示に使える) ----
arm = rig.make_armature()
def region(p):
    b = max(((k, v) for k, v in p['w'][len(p['w']) // 2].items()), key=lambda q: q[1])[0]
    s = {k for d in p['w'] for k in d}
    if s == {'head'}: return 'Head'
    if b in ('body', 'wheel_L') and len(s) == 1: return 'Hull'
    if b == 'leg_main': return 'Leg_Main'
    if b == 'leg_side_L': return 'Leg_Side'
    if len(s) == 1 and b.endswith('_L') and b != 'clavicle_L': return 'Arm'
    return 'Torso'
# 各パートのUV範囲
i = 0
for p in P: n = sum(len(f) for f in p['faces']); p['uv'] = uv[i:i + n]; i += n
def muv(parts, mirror):
    out = []
    for p in parts:
        j = 0
        for f in p['faces']: q = p['uv'][j:j + len(f)]; out.append(q[::-1] if mirror else q); j += len(f)
    return np.concatenate(out)
G = {}
for p in P: G.setdefault(region(p), []).append(p)
stats = {}; tot = 0
for g, ps in G.items():
    left = [p for p in ps if p['side'] == 'L']; jobs = [(g, [(ps, False), (left, True)])] if g not in ('Arm', 'Leg_Side') else [(g + '_L', [(ps, False)]), (g + '_R', [(left, True)])]
    for name, sets in jobs:
        C, F, M, WW, SM, UVs, off = [], [], [], [], [], [], 0
        for q, mir in sets:
            if not q: continue
            c, f, m, ww, s = merge(q, mir); C.append(c); F += [tuple(v + off for v in t) for t in f]; M += m; WW += ww; SM += s; UVs.append(muv(q, mir)); off += len(c)
        used = sorted(set(M)); ob = mk('Sera_' + name, np.concatenate(C), F, [used.index(x) for x in M], SM, np.concatenate(UVs), [mats[u] for u in used])
        vg = {}
        for i, d in enumerate(WW):
            for b, v in d.items():
                if v > .004: vg.setdefault(b, []).append((i, v))
        for b, l in sorted(vg.items()):
            grp = ob.vertex_groups.new(name=b)
            for i, v in l: grp.add([i], v, 'REPLACE')
        mo = ob.modifiers.new('wn', 'WEIGHTED_NORMAL'); mo.keep_sharp = True; mo.weight = 60
        bpy.context.view_layer.objects.active = ob; bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.ops.object.modifier_apply(modifier='wn')
        ob.parent = arm; ob.modifiers.new('Armature', 'ARMATURE').object = arm
        ob.data.calc_loop_triangles(); stats[name] = len(ob.data.loop_triangles); tot += stats[name]
_a = rig.actions; rig.actions = lambda arm: {'Idle-loop': _a(arm)['Idle-loop']}   # ゲームでは待機だけ使う
info = rig.make_actions(arm)
print('tris', tot, stats, 'bones', len(arm.data.bones))
json.dump(dict(unit='m', height=8.0, triangles=tot, meshes=stats, animations=info,
    joints={pb.name: dict(label=pb['label_ja'], parent=pb.parent.name, limit_deg=dict(x=list(pb['limit_deg'])[0:2], y=list(pb['limit_deg'])[2:4], z=list(pb['limit_deg'])[4:6])) for pb in arm.pose.bones if 'limit_deg' in pb}),
    open(os.path.join(OUT, 'SeraBoss_joints.json'), 'w'), ensure_ascii=False, indent=1)
bpy.ops.object.select_all(action='SELECT'); bpy.context.scene.frame_set(0)
img.pack()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'SeraBoss.blend'), compress=True)
import logging; logging.disable(logging.WARNING)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'SeraBoss.glb'), export_format='GLB', export_image_format='JPEG', export_image_quality=90, export_animations=True, export_animation_mode='ACTIONS',
    export_force_sampling=True, export_optimize_animation_size=True, export_extras=True, export_yup=True, export_skins=True, export_def_bones=False, export_rest_position_armature=True, export_tangents=False, export_materials='EXPORT')
print('done', round(time.time() - T0, 1), os.path.getsize(os.path.join(OUT, 'SeraBoss.glb')) // 1024, 'KB')
