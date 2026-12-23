import json,struct,sys
def load(p='out/KITE_v2.glb'):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; return json.loads(b[20:20+n]), b[20+n+8:]
if __name__=='__main__':
    j,_=load(); N={n.get('name'):n for n in j['nodes']}
    print(len(j['nodes']),'nodes',len(j['meshes']),'meshes',[m['name'] for m in j['materials']]); 
    for a in j['animations']: print(a['name'],len(a['channels']),'ch',len(a['samplers']))
    for k in ('Body','Pelvis','Thigh_L','Shin_L','Nose'): print(k,N[k].get('translation'),N[k].get('rotation'))
