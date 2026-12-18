"""Pack the approved WR05 IK/2 motion without generating a new motion.
Run from the repository root: python tools/wr05/bake_approved.py
Requires NumPy and SciPy (same as the R16 baker). Ready pose is preserved.
"""
import base64
import json
import re
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

root = Path(__file__).resolve().parents[2]
source = Path(__file__).with_name('approved_low35.json')
output = root / 'assets/wr05/poses.gd'
old = output.read_text()
ready = base64.b64decode(re.search(r'const FRAMES = "([^"]+)"', old)[1])[:178]
joints = json.loads(re.search(r'const JOINTS = (\[[^\n]+\])', old)[1])
parents = {'Waist': None, 'Torso': 'Waist', 'Chest': 'Torso', 'Neck': 'Chest', 'Head': 'Neck'}
for side in ('_L', '_R'):
    for chain in [('Chest', 'Shoulder', 'UpperArm', 'Forearm', 'Hand'), ('Waist', 'Thigh', 'LowerLeg', 'Foot')]:
        for parent, name in zip(chain, chain[1:]):
            parents[name + side] = parent if parent in ('Chest', 'Waist') else parent + side

# The exact WHT fitted bind and the actual R16 sword-local grip centre.
waist_bind = np.array([0., 1.05102907, 0.])
shoulder_bind = {s: np.array([sign * .26434014, .15037313, .075978]) for s, sign in [('L', -1), ('R', 1)]}
shaft_center = .202051765

def packed(row):
    return np.rint(np.array(row) * 32767).clip(-32767, 32767).astype('<i2').tobytes()

def get_vertices(glb, part):
    data = glb.read_bytes()
    n = struct.unpack_from('<I', data, 12)[0]
    doc = json.loads(data[20:20+n])
    buf = data[28+n:]
    result = []
    for node in doc['nodes']:
        if part not in node['name']:
            continue
        for prim in doc['meshes'][node['mesh']]['primitives']:
            acc = doc['accessors'][prim['attributes']['POSITION']]
            view = doc['bufferViews'][acc['bufferView']]
            pos = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
            result.append(np.ndarray((acc['count'], 3), dtype='<f4', buffer=buf,
                                     offset=pos, strides=(view.get('byteStride', 12), 4)))
    return np.vstack(result)

feet = {s: get_vertices(root / 'models/modular/white_r9.glb', f'__Foot_{s}__') for s in ('L', 'R')}
# Old WAIT/NEXUS still uses the previous right and left socket relation.
ready_sword = Rotation.from_quat(np.frombuffer(ready, '<i2')[joints.index('Sword')*4:][:4])
right = np.array([.110, -.061, 0.])
left = np.array([-.110, -.061, 0.])
old_slot = np.array([0., 0., -.077051765])
rows = bytearray(ready)
grasps = bytearray(packed(np.r_[right - ready_sword.apply(old_slot), left, old_slot - [0, 0, .25]]))
heights = [0]
source_data = json.loads(source.read_text())
for frame in source_data['frames']:
    bones = frame['bones']
    world = {}
    def fk(name):
        if name not in world:
            local = bones[name]
            pos, rot = np.array(local[:3]), Rotation.from_quat(local[3:])
            parent = parents[name]
            if parent:
                p, q = fk(parent)
                pos, rot = p + q.apply(pos), q * rot
            world[name] = (pos, rot)
        return world[name]
    rp, rq = fk('Hand_R')
    lp, lq = fk('Hand_L')
    sp, sq = np.array(frame['WR05'][:3]), Rotation.from_quat(frame['WR05'][3:])
    relative_sword = rq.inv() * sq
    right_offset = rq.inv().apply(sp-rp)
    left_contact = np.array([0., 0., frame['grip']['left'] - shaft_center])
    left_grasp = lq.inv().apply(sp + sq.apply(left_contact) - lp)
    pose = [v for name in joints for v in (relative_sword.as_quat() if name == 'Sword' else bones[name][3:])]
    for s in ('L', 'R'):
        pose.extend(np.array(bones['Shoulder_'+s][:3]) - shoulder_bind[s])
    pose.extend(np.array(bones['Waist'][:3]) - waist_bind)
    rows.extend(packed(pose))
    grasps.extend(packed(np.r_[right_offset, left_grasp, left_contact]))
    heights.append(max(0, round(min((fk('Foot_'+s)[1].apply(feet[s]) + fk('Foot_'+s)[0])[:,1].min() for s in ('L', 'R')) * 1000)))

attacks = source_data['attacks']
start = [a['windup']+1 for a in attacks]
follow = [a['followThrough']+1 for a in attacks]
end = start[1:] + [follow[-1]]
hit = [a['hit']+1 for a in attacks]
output.write_text('extends RefCounted\n# Approved WR05 LowDeep35: original ready + 135 authored 60 Hz frames.\n'
    '# Frame indices in game are editor indices + 1.\n'
    f'const JOINTS = {json.dumps(joints)}\n'
    f'const START = {start}\nconst END = {end}\nconst HIT = {hit}\nconst FOLLOW = {follow}\n'
    f'const HEIGHT_MM = {heights}\nconst STRIDE = 178\nconst GRASP_STRIDE = 18\n'
    f'const FRAMES = "{base64.b64encode(rows).decode()}"\n'
    f'const GRASPS = "{base64.b64encode(grasps).decode()}"\n')
