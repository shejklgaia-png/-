"""骨・可動域・動作の定義"""
import math, bpy
import idle
from mathutils import Vector, Matrix, Quaternion
from model import J, V, FING, SAX, WAX, LAT, FWD, UP

SCALE = 1.0          # build.py が全高8mに合わせて設定

# 可動域(度) X=主の曲げ, Y=ひねり, Z=横振り   日本語ラベルはビューア用
LIMITS = {
    'body':       ('機体の傾き',   (-35, 35), (-180, 180), (-30, 30)),
    'spine1':     ('腰',          (-15, 20), (-25, 25), (-14, 14)),
    'spine2':     ('腹',          (-15, 20), (-25, 25), (-14, 14)),
    'chest':      ('胸',          (-15, 20), (-20, 20), (-12, 12)),
    'neck':       ('首',          (-15, 18), (-25, 25), (-12, 12)),
    'head':       ('頭',          (-18, 16), (-40, 40), (-15, 15)),
    'clavicle':   ('肩の付け根',   (-8, 14), (0, 0), (-10, 14)),
    'upperarm':   ('肩',          (-50, 150), (-60, 60), (-12, 95)),
    'forearm':    ('肘',          (-3, 125), (-70, 70), (0, 0)),
    'hand':       ('手首',        (-45, 55), (0, 0), (-20, 20)),
    'finger1':    ('指の付け根',   (-20, 75), (0, 0), (-5, 7)),
    'finger2':    ('指の中間',     (-15, 85), (0, 0), (0, 0)),
    'finger3':    ('指先',        (-15, 65), (0, 0), (0, 0)),
    'thumb1':     ('親指の付け根', (-25, 40), (0, 0), (-15, 15)),
    'thumb2':     ('親指',        (-10, 55), (0, 0), (0, 0)),
    'thumb3':     ('親指の先',     (-10, 60), (0, 0), (0, 0)),
    'leg_main':   ('主脚',        (-60, 80), (0, 0), (0, 0)),
    'leg_side':   ('側脚',        (-25, 95), (0, 0), (0, 0)),
    'wheel':      ('円盤',        (0, 0), (-180, 180), (0, 0)),
}
def limkey(b):
    k = b[:-2] if b[-2:] in ('_L', '_R') else b
    for f in ('index', 'middle', 'ring', 'pinky'):
        if k.startswith(f): return 'finger' + k[-1]
    return k

def bones():
    """(名前, 頭, 尾, 親, X軸)"""
    c = lambda d, t: (d.normalized().cross(t)).normalized()
    B = [('root', V(0, 0, 0), V(0, 0, .8), None, LAT),
         ('body', J['body'], J['spine1'] , 'root', LAT),
         ('spine1', J['spine1'], J['spine2'], 'body', LAT), ('spine2', J['spine2'], J['chest'], 'spine1', LAT),
         ('chest', J['chest'], J['neck'], 'spine2', LAT), ('neck', J['neck'], J['head'], 'chest', LAT),
         ('head', J['head'], J['head_end'], 'neck', LAT),
         ('leg_main', J['leg'], J['leg_end'], 'body', c(J['leg_end'] - J['leg'], FWD))]
    d = J['sleg_end'] - J['sleg']; a = SAX if SAX.cross(d).z > 0 else -SAX
    side = [('wheel_L', J['wheel'], J['wheel'] + WAX * .35, 'body', c(WAX, UP)),
            ('leg_side_L', J['sleg'], J['sleg_end'], 'body', a),
            ('clavicle_L', J['clav'], J['sh'], 'chest', c(J['sh'] - J['clav'], UP)),
            ('upperarm_L', J['sh'], J['el'], 'clavicle_L', c(J['el'] - J['sh'], FWD)),
            ('forearm_L', J['el'], J['wr'], 'upperarm_L', c(J['wr'] - J['el'], FWD)),
            ('hand_L', J['wr'], J['hand_end'], 'forearm_L', c(J['hand_end'] - J['wr'], -LAT))]
    for nm, ch in FING.items():
        par = 'hand_L'
        for bn, h, t, x in ch: side.append((bn, h, t, par, x)); par = bn
    m = lambda p: Vector((-p.x, p.y, p.z)); R = lambda n: n[:-2] + '_R' if n.endswith('_L') else n
    for n, h, t, p, x in side:
        B.append((n, h, t, p, x))
    for n, h, t, p, x in side:
        B.append((R(n), m(h), m(t), R(p), Vector((x.x, -x.y, -x.z))))
    return [(n, h * SCALE, t * SCALE, p, x) for n, h, t, p, x in B]

def make_armature():
    ad = bpy.data.armatures.new('SeraBoss_Rig'); ob = bpy.data.objects.new('SeraBoss', ad)
    bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, h, t, p, x in bones():
        b = ad.edit_bones.new(n); b.head = h; b.tail = t
        if p: b.parent = ad.edit_bones[p]
        y = (t - h).normalized(); x = (x - y * x.dot(y)).normalized(); b.align_roll(x.cross(y)); b.use_deform = n != 'root'
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in ob.pose.bones:
        pb.rotation_mode = 'XYZ'; k = limkey(pb.name)
        if k not in LIMITS: continue
        lb, lx, ly, lz = LIMITS[k]; r = pb.name.endswith('_R')
        if r: ly, lz = (-ly[1], -ly[0]), (-lz[1], -lz[0])
        pb['label_ja'] = lb; pb['limit_deg'] = [*lx, *ly, *lz]
        if k in ('wheel', 'body'): continue
        c = pb.constraints.new('LIMIT_ROTATION'); c.owner_space = 'LOCAL'; c.use_transform_limit = True
        for ax, l in zip('xyz', (lx, ly, lz)):
            setattr(c, f'use_limit_{ax}', True); setattr(c, f'min_{ax}', math.radians(l[0])); setattr(c, f'max_{ax}', math.radians(l[1]))
    ad.display_type = 'STICK'; ob.show_in_front = True
    return ob

# ---------------- 動作 ----------------
FI = [f'{f}{i}' for f in ('index', 'middle', 'ring', 'pinky') for i in (1, 2, 3)]
def hand(c, s='*', th=None):
    """指をまとめて曲げる"""
    d = {f'{f}{s}': (c * (1.0 if f[-1] == '1' else 1.1 if f[-1] == '2' else .8), 0, 0) for f in FI}
    t = c * .5 if th is None else th
    d.update({f'thumb1{s}': (t * .5, 0, 0), f'thumb2{s}': (t, 0, 0), f'thumb3{s}': (t, 0, 0)}); return d

def expand(p):
    o = {}
    if p.get('_raw'): return {k: v for k, v in p.items() if k != '_raw'}
    for k, v in p.items():
        if k.endswith('*'): o[k[:-1] + '_L'] = v; o[k[:-1] + '_R'] = (v[0], -v[1], -v[2])
        elif k.endswith('_R') and len(v) == 3: o[k] = (v[0], -v[1], -v[2])      # 左右とも「左腕の符号」で書く
        else: o[k] = v
    return o

def actions(arm):
    A = {}; s = lambda t, p=0: math.sin(2 * math.pi * (t + p))
    A['Idle-loop'] = (idle.keys(arm), True, '待機')
    ST = idle.stance
    # 移動: 前傾して滑空
    K = []
    for i in range(9):
        t = i / 8; K.append((1 + i * 6, {'@body': (0, .35 + .05 * s(t), 0), 'body': (15 + 1.5 * s(t, .25), 0, 2 * s(t)), 'spine1': (4, 0, 0), 'spine2': (4 + s(t), 0, 0), 'chest': (2, 0, 0), 'neck': (-8, 0, 0), 'head': (-14 + 1.5 * s(t, .3), 0, 0),
            'clavicle*': (0, 0, 0), 'upperarm*': (-32 + 3 * s(t, .1), 0, 14 + 2 * s(t)), 'forearm*': (16 + 4 * s(t, .2), 0, 0), 'hand*': (8, 0, 0), **hand(18 + 4 * s(t, .4)),
            'leg_main': (-26 + 3 * s(t, .5), 0, 0), 'leg_side*': (30 + 4 * s(t, .4), 0, 0), 'wheel*': (0, 360 * t, 0)}))
    A['Move-loop'] = (K, True, '移動')
    N = {'@body': (0, .27, 0), 'body': (0, 0, 0), 'spine1': (0, 0, 0), 'spine2': (0, 0, 0), 'chest': (0, 0, 0), 'neck': (0, 0, 0), 'head': (0, 0, 0), 'clavicle*': (0, 0, 0), 'upperarm*': (0, 0, 3), 'forearm*': (7, 0, 0), 'hand*': (0, 0, 0), **hand(6), 'leg_main': (0, 0, 0), 'leg_side*': (5, 0, 0), 'wheel*': (0, 0, 0)}
    P = lambda **k: {**N, **{a.replace('__', '*').replace('at_', '@'): b for a, b in k.items()}}
    # 主脚の蹴り上げ斬り
    # 攻撃の出だしと戻りで、腕を先に外へ開いて腰の側端をよける
    esc = lambda f: (f, {'_raw': True, 'upperarm_R': (0, -5, -30), 'upperarm_L': (-4, 20, 44), 'forearm_R': (30, -10, 0)})
    A['Attack_LegSlash'] = ([(1, ST()),
        (18, P(at_body=(0, .75, 0), body=(16, 0, 0), spine1=(8, 0, 0), chest=(6, 0, 0), head=(-14, 0, 0), upperarm__=(-35, 0, 28), forearm__=(28, 0, 0), leg_main=(-48, 0, 0), leg_side__=(35, 0, 0), wheel__=(0, 60, 0))),
        (23, P(at_body=(0, .85, 0), body=(16, 0, 0), spine1=(9, 0, 0), chest=(7, 0, 0), head=(-15, 0, 0), upperarm__=(-38, 0, 30), forearm__=(30, 0, 0), leg_main=(-52, 0, 0), leg_side__=(38, 0, 0), wheel__=(0, 80, 0))),
        (31, P(at_body=(0, 1.0, .6), body=(-30, 0, 0), spine1=(-6, 0, 0), chest=(-4, 0, 0), neck=(10, 0, 0), head=(12, 0, 0), upperarm__=(22, 0, 48), forearm__=(12, 0, 0), leg_main=(74, 0, 0), leg_side__=(62, 0, 0), wheel__=(0, 420, 0))),
        (38, P(at_body=(0, .95, .6), body=(-33, 0, 0), spine1=(-7, 0, 0), chest=(-4, 0, 0), neck=(12, 0, 0), head=(13, 0, 0), upperarm__=(24, 0, 52), forearm__=(16, 0, 0), leg_main=(78, 0, 0), leg_side__=(66, 0, 0), wheel__=(0, 470, 0))),
        (58, P(at_body=(0, .62, .1), body=(-6, 0, 0), head=(3, 0, 0), leg_main=(14, 0, 0), upperarm__=(4, 0, 10), leg_side__=(14, 0, 0), wheel__=(0, 530, 0))), (76, ST(wheel=540))], False, '主脚斬り')
    # 両手の爪
    A['Attack_Claw'] = ([(1, ST()), esc(6),
        (16, P(at_body=(0, .25, -.2), body=(-6, 14, 0), spine2=(-5, 14, 0), chest=(-6, 14, 0), head=(4, -30, 0), clavicle_R=(12, 0, 0), upperarm_R=(116, 0, 50), forearm_R=(70, 0, 0), hand_R=(-20, 0, 0), upperarm_L=(-24, 0, 16), forearm_L=(35, 0, 0), **hand(14, '_R'), leg_main=(-12, 0, 0), leg_side__=(18, 0, 0), wheel__=(0, 40, 0))),
        (22, P(at_body=(0, .22, .5), body=(14, -16, 0), spine2=(10, -16, 0), chest=(8, -16, 0), head=(-8, 26, 0), clavicle_R=(0, 0, 8), upperarm_R=(72, 0, -4), forearm_R=(10, 0, 0), hand_R=(24, 0, 0), upperarm_L=(-30, 0, 20), forearm_L=(30, 0, 0), **hand(26, '_R'), leg_main=(-20, 0, 0), leg_side__=(26, 0, 0), wheel__=(0, 130, 0))),
        (34, P(at_body=(0, .25, .5), body=(-4, -16, 0), spine2=(-4, -14, 0), chest=(-6, -14, 0), head=(4, 30, 0), clavicle_L=(12, 0, 0), upperarm_L=(116, 0, 50), forearm_L=(70, 0, 0), hand_L=(-20, 0, 0), upperarm_R=(-24, 0, 16), forearm_R=(35, 0, 0), **hand(14, '_L'), leg_main=(-14, 0, 0), leg_side__=(20, 0, 0), wheel__=(0, 200, 0))),
        (40, P(at_body=(0, .22, 1.0), body=(15, 16, 0), spine2=(10, 16, 0), chest=(8, 16, 0), head=(-8, -26, 0), clavicle_L=(0, 0, 8), upperarm_L=(72, 0, -4), forearm_L=(10, 0, 0), hand_L=(24, 0, 0), upperarm_R=(-30, 0, 20), forearm_R=(30, 0, 0), **hand(26, '_L'), leg_main=(-20, 0, 0), leg_side__=(26, 0, 0), wheel__=(0, 290, 0))),
        esc(61), (68, ST(wheel=360))], False, '爪連撃')
    # 回転: 側脚を開いて薙ぎ払う
    A['Attack_Spin'] = ([(1, ST()), esc(7),
        (16, P(at_body=(0, .22, 0), body=(8, 40, 0), spine1=(6, 12, 0), head=(-8, 20, 0), upperarm__=(6, 0, 34), forearm__=(46, 0, 0), leg_side__=(0, 0, 0), leg_main=(10, 0, 0), wheel__=(0, 30, 0))),
        (30, P(at_body=(0, .55, 0), body=(6, -200, 0), spine1=(0, -10, 0), upperarm__=(0, 0, 78), forearm__=(8, 0, 0), leg_side__=(48, 0, 0), leg_main=(26, 0, 0), wheel__=(0, 360, 0))),
        (48, P(at_body=(0, .55, 0), body=(6, -600, 0), spine1=(0, -10, 0), upperarm__=(0, 0, 80), forearm__=(6, 0, 0), leg_side__=(50, 0, 0), leg_main=(26, 0, 0), wheel__=(0, 900, 0))),
        (62, P(at_body=(0, .35, 0), body=(-4, -735, 0), spine1=(0, 8, 0), upperarm__=(0, 0, 24), leg_side__=(16, 0, 0), leg_main=(4, 0, 0), wheel__=(0, 1060, 0))),
        (82, ST(turn=-720, wheel=1080))], False, '回転斬り')
    # 撃破: 主脚が折れ、機体が地面に落ちる
    dn = P(at_body=(0, -3.80, .3), body=(9, 0, 4), spine1=(18, 0, 0), spine2=(17, 0, 3), chest=(14, 0, 4), neck=(14, 0, 0), head=(14, 8, 6), clavicle__=(-6, 0, 0), upperarm__=(14, 0, 6), forearm__=(18, 0, 0), hand__=(12, 0, 0), **hand(16), leg_main=(-58, 0, 0), leg_side__=(40, 0, 0), wheel__=(0, 120, 0))
    A['Down'] = ([(1, ST()), (12, P(at_body=(0, .68, -.4), body=(-20, 0, -6), spine1=(-10, 0, 0), chest=(-10, 0, 0), head=(-14, -14, 0), upperarm__=(20, 0, 40), forearm__=(25, 0, 0), leg_main=(16, 0, 0), leg_side__=(34, 0, 0), wheel__=(0, 40, 0))),
        (23, {**dn, '@body': (0, -1.15, -.1), 'body': (-4, 0, 0), 'spine1': (4, 0, 0), 'spine2': (4, 0, 0), 'chest': (0, 0, 0), 'head': (-4, 0, 0), 'leg_main': (-46, 0, 0)}),
        (34, {**dn, '@body': (0, -3.80, .2)}), (40, {**dn, '@body': (0, -3.62, .25), 'spine1': (12, 0, 0), 'chest': (8, 0, 0)}), (47, {**dn, '@body': (0, -3.80, .3)}), (90, {**dn, 'head': (16, 10, 8), 'spine1': (20, 0, 0)})], False, '撃破')
    return A

def make_actions(arm):
    sc = bpy.context.scene; sc.render.fps = 30; arm.animation_data_create(); info = {}
    for name, (keys, loop, label) in actions(arm).items():
        act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act
        for pb in arm.pose.bones: pb.rotation_euler = (0, 0, 0); pb.location = (0, 0, 0)
        for fr, p in keys:
            for b, v in expand(p).items():
                if b[0] == '@':
                    pb = arm.pose.bones[b[1:]]; pb.location = [a * SCALE for a in v]; pb.keyframe_insert('location', frame=fr - 1, group=pb.name)
                else:
                    pb = arm.pose.bones[b]; pb.rotation_euler = [math.radians(a) for a in v]; pb.keyframe_insert('rotation_euler', frame=fr - 1, group=pb.name)
        fcs = [fc for ly in act.layers for st in ly.strips for cb in st.channelbags for fc in cb.fcurves]
        for fc in fcs:
            spin = 'wheel' in fc.data_path and loop
            for k in fc.keyframe_points: k.interpolation = 'LINEAR' if spin else 'BEZIER'; k.handle_left_type = k.handle_right_type = 'AUTO_CLAMPED'
            if loop: fc.modifiers.new('CYCLES')
            fc.update()
        info[name] = dict(label=label, loop=loop, frames=keys[-1][0] - 1)
    arm.animation_data.action = None
    for pb in arm.pose.bones: pb.rotation_euler = (0, 0, 0); pb.location = (0, 0, 0)
    return info
