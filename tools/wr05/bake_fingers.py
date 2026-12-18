"""Build the approved finger stream and fixed geometry-to-joint profiles.
Input: actual game rig mesh capture, no new animation synthesis.
Usage: python tools/wr05/bake_fingers.py /path/to/hands_runtime.json
"""
import sys, json, base64, struct
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.optimize import linear_sum_assignment
from scipy.spatial.transform import Rotation
root=Path(__file__).resolve().parents[2]; dst=root/'assets/wr05'
src=json.loads(Path(__file__).with_name('approved_low35.json').read_text()); H=json.loads(Path(sys.argv[1]).read_text())
# One identity ready pose; authored frames follow at their actual index+1.
ready=np.tile([0,0,0,0,0,0,1],(2,15,1))
frames=np.array([ready]+[ [f['fingerTransforms'][s] for s in 'RL'] for f in src['frames']])
stream=np.rint(frames*32767).clip(-32767,32767).astype('<i2').tobytes()
(dst/'fingers.gd').write_text('extends RefCounted\n# Approved 60 Hz hand-local segment deltas: R then L, MCP/PIP/DIP per digit.\nconst STRIDE = 420\nconst FRAMES = "'+base64.b64encode(stream).decode()+'"\n')

def groups(surface):
 v=np.array(surface['v']); idx=np.array(surface['i'] or list(range(len(v)))).reshape(-1,3)
 uv,inv=np.unique(np.rint(v*20000).astype(int),axis=0,return_inverse=True);idx=inv[idx]
 a=np.stack((idx[:,0],idx[:,1],idx[:,0],idx[:,2],idx[:,1],idx[:,2]),1).reshape(-1,2)
 _,labs=connected_components(coo_matrix((np.ones(len(a)),(a[:,0],a[:,1])),shape=(len(uv),len(uv))),directed=False)
 out=[np.flatnonzero(labs[inv]==k) for k in np.unique(labs)]
 return v,sorted(out,key=lambda row:(-len(row),*v[row].mean(0)))

def raw_white(side):
 blob=(root/'models/modular/white_r9.glb').read_bytes();size=struct.unpack_from('<I',blob,12)[0]
 g=json.loads(blob[20:20+size]);buf=blob[28+size:]
 node=next(n for n in g['nodes'] if f'__Hand_{side}__' in n['name'])
 a=g['accessors'][g['meshes'][node['mesh']]['primitives'][0]['attributes']['POSITION']];v=g['bufferViews'][a['bufferView']]
 return np.ndarray((a['count'],3),dtype='<f4',buffer=buf,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',12),4))
white={s:[raw_white(s)[g] for g in src['fingerVertexIndices'][s]] for s in 'RL'}
# Explicit component identification on the inspected existing hand surfaces.
# Lists are index/middle/ring/little followed by thumb, sorted by digit order.
fused={
 'R07':{'R':[[5],[6],[4],[3],[10,11]],'L':[[5],[3],[4],[6],[11,10]]},
 'S04':{'R':[[4],[3],[2],[1],[5]],'L':[[1],[2],[3],[4],[5]]},
 'S13':{'R':[[1],[2],[3],[4],[0]],'L':[[4],[3],[2],[1],[0]]},
 'VSP':{'R':[[4],[6],[5],[2],[1]],'L':[[5],[3],[4],[2],[1]]},
}
# Measured shaft centres in the respective hand frame. Side X is mirrored.
contact={'R07':[.220,-.066,.060],'S04':[.139,-.002,-.009], 'S13':[.143,-.045,0.], 'VSP':[.078,-.020,-.007]}
profiles={}; legacy={}
def fmtvec(v):return 'Vector3('+', '.join(f'{x:.7g}' if abs(x)>1e-9 else '0.0' for x in v)+')'
for side in 'RL':
 sgn=1 if side=='R' else -1
 # Legacy box is split into rigid sub-boxes. Preserve source material and
 # reuse its box topology/UV; the original remains the non-WR05 hand.
 # Keep profile sub-boxes within the stock hand's scale; use WHT component
 # orientations and its measured grip centre as the rigging reference.
 m=next(m for m in H['WHT'] if m['parent']=='Hand_'+side); v,_=groups(m['surfs'][0]); boxes=[]
 assigned=set(j for group in src["fingerVertexIndices"][side] for j in group); raw=raw_white(side)
 for i,p in enumerate([raw[[j for j in range(len(raw)) if j not in assigned]]]+white[side]):
  if i==0:
   # Compact palm volume, separate from the digits.
   center=(p.min(0)+p.max(0))/2; b=np.eye(3); ext=(p.max(0)-p.min(0))/2
  else:
   cov=np.cov(p.T);_,b=np.linalg.eigh(cov);b[:,2]*=np.linalg.det(b)
   local=p@b; center=((local.min(0)+local.max(0))/2)@b.T;ext=(local.max(0)-local.min(0))/2
  # Small cut clearance for box fingers; all 16 links share the same material.
  boxes.append((center,ext*.94,Rotation.from_matrix(b).as_quat()))
 legacy[side]=boxes

for key in ['WHT','ARIA','D02','R07','S04','S13','VSP']:
 for m in H[key]:
  if 'Porcelain' in m['name']:continue
  side=m['parent'][-1]; v,parts=groups(m['surfs'][0]); bone=np.zeros(len(v),dtype=int); second=np.zeros(len(v),dtype=int); mix=np.zeros(len(v))
  piv=np.zeros((15,3)); axis=np.array([0.,0.,1.]); mode='direct' if key in ['WHT','ARIA','D02'] else 'retarget'
  if mode=='direct':
   centers=np.array([p.mean(0) for p in white[side]])
   candidates=np.array([v[g].mean(0) for g in parts]); dist=np.linalg.norm(centers[:,None,:]-candidates[None,:,:],axis=2)
   ii,jj=linear_sum_assignment(dist)
   for i,j in zip(ii,jj):bone[parts[j]]=i+1
   print(key,side,'matched',len(ii),'max center drift mm',round(dist[ii,jj].max()*1000,2))
  else:
   choices=fused[key][side];sgn=1 if side=='R' else -1
   cks=np.array([v[parts[a[0]]].mean(0) for a in choices[:4]])
   axis=cks[-1]-cks[0]; axis=axis/np.linalg.norm(axis)
   center=np.array(contact[key])*[sgn,1,1]
   outward=np.array([sgn,0.,0.]);outward-=axis*np.dot(outward,axis);outward/=np.linalg.norm(outward)
   up=np.cross(axis,outward)*sgn;up/=np.linalg.norm(up)
   for digit,indices in enumerate(choices):
    ix=np.concatenate([parts[i] for i in indices]);p=v[ix]
    if digit<4:
     rel=p-center; angles=np.arctan2(rel@outward,rel@up)
     # Front fingers fold from dorsal proximal link to the lower tip. Use
     # angular position around the actual shaft instead of global X cuts.
     ordered=np.sort(angles); gaps=np.diff(np.r_[ordered,ordered[0]+2*np.pi]); start=ordered[(int(np.argmax(gaps))+1)%len(ordered)]
     angles=(angles-start)%(2*np.pi); low,high=np.percentile(angles,[0,100]);phase=np.clip((angles-low)/max(.001,high-low),0,1)
    else:
     # Thumb closes from its root beside the cuff toward the lower palm.
     unique=np.unique(p,axis=0);direction=unique[np.argmin(unique[:,1])]-unique[np.argmax(unique[:,1])];direction/=np.linalg.norm(direction)
     scalar=p@direction;phase=(scalar-scalar.min())/max(.001,scalar.max()-scalar.min())
    # 3 joints with local smooth weights at the existing joined shell seams.
    # Identical vertices share the exact same weights, including UV seams.
    for j,frac in enumerate([.06,.39,.73]):
     order=np.argsort(abs(phase-frac))[:max(4,len(p)//9)];piv[digit*3+j]=p[order].mean(0)
    t=np.clip(phase*3-.5,0,2); a=np.floor(t).astype(int);b=np.minimum(a+1,2)
    bone[ix]=digit*3+a+1;second[ix]=digit*3+b+1;mix[ix]=t-a
   print(key,side,'mapped vertices',np.count_nonzero(bone),'of',len(v))
  scaled=v.astype(np.float32)*np.float32(20000); coords=(np.sign(scaled)*np.floor(np.abs(scaled)+np.float32(.5))).astype(int); records={}
  for xyz,a,b,w in zip(coords,bone,second,mix):
   k=tuple(xyz); val=(int(a),int(b),int(round(w*255)))
   if k in records and records[k]!=val:raise ValueError((m['name'],k,records[k],val))
   records[k]=val
  packed=b''.join(struct.pack('<hhhBBB',*k,*records[k]) for k in sorted(records))
  profiles[m['name']]=(mode,base64.b64encode(packed).decode(),piv,axis)
lines=['extends RefCounted','# Production mesh coordinates in 0.05 mm units, segment ids + blend weights.','const PROFILES = {']
for k,(mode,encoded,piv,axis) in profiles.items():
 lines.append(f'    {json.dumps(k)}: {{"mode": "{mode}", "points": "{encoded}", "pivots": [{", ".join(fmtvec(x) for x in piv)}], "axis": {fmtvec(axis)}}},')
lines+=['}','const LEGACY_BOXES = {']
for side,boxes in legacy.items():
 lines.append(f'    "{side}": [')
 for c,e,q in boxes:lines.append('        ['+fmtvec(c)+', '+fmtvec(e)+', Quaternion('+','.join(f'{x:.8g}' for x in q)+')],')
 lines.append('    ],')
lines+=['}'];(dst/'hand_profiles.gd').write_text('\n'.join(lines)+'\n')
