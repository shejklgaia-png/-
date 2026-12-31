import json,struct,numpy as np
CT={5120:('i1',1),5121:('u1',1),5122:('<i2',2),5123:('<u2',2),5125:('<u4',4),5126:('<f4',4)}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); return j,bytearray(b[20+n+8:])
def acc(j,B,i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; d,s=CT[a['componentType']]; c=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',s*c)
    r=np.ndarray((a['count'],c),d,buffer=bytes(B),offset=o,strides=(st,s)).copy()
    if a.get('normalized'): r=r/np.iinfo(np.dtype(d)).max
    return r
def world(j):
    W={}
    def loc(n):
        if 'matrix' in n: return np.array(n['matrix'],float).reshape(4,4).T
        M=np.eye(4); q=n.get('rotation',[0,0,0,1]); x,y,z,w=q
        R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        M[:3,:3]=R*np.array(n.get('scale',[1,1,1])); M[:3,3]=n.get('translation',[0,0,0]); return M
    def rec(i,P):
        W[i]=P@loc(j['nodes'][i]); [rec(c,W[i]) for c in j['nodes'][i].get('children',[])]
    for r in j['scenes'][j.get('scene',0)]['nodes']: rec(r,np.eye(4))
    return W
def prims(j,B):
    W=world(j)
    for i,n in enumerate(j['nodes']):
        if 'mesh' not in n: continue
        for k,p in enumerate(j['meshes'][n['mesh']]['primitives']):
            A={a:acc(j,B,q) for a,q in p['attributes'].items()}; I=acc(j,B,p['indices'])[:,0].astype(int).reshape(-1,3) if 'indices' in p else np.arange(len(A['POSITION'])).reshape(-1,3)
            yield i,n.get('name'),k,p,A,I,W[i]
