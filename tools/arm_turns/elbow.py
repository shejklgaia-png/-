"""1機の左肘の向き(φ、度)を、長剣ロイヤル3段目の間だけ置き換える。 python3 elbow.py 元のarm_turns_combo.gd 出力 向き [機体の腕の型式]
2026-12-31に Lバルキリー(VAL)を -60 にして、左の前腕が腰へ入る量を減らした。続けて hip などで測る。"""
import sys,json,re,base64,numpy as np
src,dst,add=sys.argv[1],sys.argv[2],float(sys.argv[3]); s=open(src).read()
def const(name):
    i=s.index('const '+name); a=s.index('{',i); d=0
    for k in range(a,len(s)):
        d+={'{':1,'}':-1}.get(s[k],0)
        if d==0: return json.loads(re.sub(r',\s*([}\]])',r'\1',s[a:k+1]))
OWN,T=const('OWN'),const('TURNS'); M=sys.argv[4] if len(sys.argv)>4 else 'VAL'
row=OWN[M]['ROYAL'] if 'ROYAL' in OWN.get(M,{}) else None; print('自分の表',[list(x) for x in row] if row else None)
SM=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
new=json.loads(json.dumps(OWN[M])); new.setdefault('ROYAL',[{},{}])
for c in('ROYAL_3','ROYAL_3L','ROYAL_3R'):
    if c in new['ROYAL'][1]: r=np.frombuffer(base64.b64decode(new['ROYAL'][1][c]),np.uint8).astype(float).reshape(-1,4)-130; r[:,3]*=.1
    else: r=np.array(T['ROYAL'][1][c],float).reshape(-1,4)
    f=np.arange(len(r)); w=SM(50,57,f)*(1-SM(100,114,f)); print(c,len(r),'φ',r[[40,56,64,80,96,110],1]); r[:,1]=r[:,1]*(1-w)+add*w; r[:,3]*=10; b=np.clip(np.round(r)+130,0,255).astype(np.uint8); new['ROYAL'][1][c]=base64.b64encode(b.tobytes()).decode()
line=re.search(r'^    "%s": (\{"[A-Z]+": \[.*\}),?$'%M,s[s.index('const OWN'):],re.M)
old=line[0]; assert s.count(old)==1; out='    "%s": %s'%(M,json.dumps(new))+(',' if old.endswith(',') else ''); s=s.replace(old,out); open(dst,'w').write(s)
