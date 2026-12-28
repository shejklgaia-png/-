"""全部のつなぎ目: 前の技の終わり(cancel)と次の技の始めの差。joint.py 表.gd [GHEAVY|FLOW]"""
import sys,re,json,gzip,base64,numpy as np
from putn import deg
t=open(sys.argv[1]).read(); a=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).astype(float); J={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',t,re.M)}
for n,j in J.items():
    if not n.startswith(sys.argv[2]) or not j['from']: continue
    o=[(round(float(deg(a[J[f]['start']+J[f]['cancel']],a[j['start']]).max()),1),f) for f in j['from']]; s=a[j['start']:j['start']+j['length']]
    print(n,'つなぎ目 最大 %.1f度 %s'%max(o),'| 1コマの最大 %.0f度 @%d'%max((deg(s[k],s[k+1]).max(),k) for k in range(len(s)-1)))
