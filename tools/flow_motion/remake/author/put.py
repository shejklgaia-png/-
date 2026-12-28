"""今の poses.gd の FLOW の行だけを、作り直した物に差し替える。使い方: put.py 作り直した.gd 今の.gd(上書きする)"""
import re,sys,json,gzip,base64,numpy as np
def rd(p):
    t=open(p).read(); return t,np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96)
CLIP=re.compile(r'^    "(\w+)": (\{"start".*\})(,?)$',re.M); STAND=re.compile(r'const STANCES = (\{.*\})')
new,a1=rd(sys.argv[1]); cur,a0=rd(sys.argv[2]); s1,s0=(json.loads(STAND.search(t)[1])['FLOW'] for t in (new,cur)); at,frm=s0['idle'],s1['idle']; d=at-frm
end=max(json.loads(m[2])['start']+json.loads(m[2])['total'] for m in CLIP.finditer(cur)); tail=[m[1] for m in CLIP.finditer(cur) if not m[1].startswith('FLOW') and json.loads(m[2])['start']>=at]
if tail: sys.exit('FLOW の後ろに別の動きがある: '+' '.join(tail))   # 行の番号がずれるので、その時は手順を足す
got={}
OLD={m[1]:json.loads(m[2]) for m in CLIP.finditer(cur)}; a0=a0.copy()
for m in CLIP.finditer(new):   # ヘヴィは、同じ場所・同じ長さのまま中身だけ替える
    if m[1].startswith('GHEAVY'):
        j=json.loads(m[2]); q=OLD[m[1]]; assert j['total']==q['total'],m[1]; a0[q['start']:q['start']+q['total']+1]=a1[j['start']:j['start']+j['total']+1]; j['start']=q['start']; got[m[1]]=json.dumps(j)
for m in CLIP.finditer(new):
    if m[1].startswith('FLOW'): j=json.loads(m[2]); j['start']+=d; got[m[1]]=json.dumps(j)
t=CLIP.sub(lambda m:'    "%s": %s%s'%(m[1],got.pop(m[1]),m[3]) if m[1] in got else m[0],cur)
if got: sys.exit('今の表に無い技: '+' '.join(got))
t=re.sub(r'(const STANCES = .*"FLOW": )\{[^}]*\}',lambda m:m[1]+json.dumps({k:v+d for k,v in s1.items()}),t)
al=np.concatenate([a0[:at],a1[frm:]]).astype('<i2'); b=al.tobytes()
t=re.sub(r'const COUNT = \d+',f'const COUNT = {len(al)}',t); t=re.sub(r'const BYTES = \d+',f'const BYTES = {len(b)}',t)
t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+base64.b64encode(gzip.compress(b,9,mtime=0)).decode()+'"',t)
open(sys.argv[2],'w').write(t); print('差し替えた',len(al),'行')
