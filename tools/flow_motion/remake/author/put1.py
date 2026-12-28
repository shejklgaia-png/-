"""袈裟斬り FLOW_1 の行だけを、試しに game/ の表へ入れる: put1.py 名前"""
import re,sys,json,gzip,base64,numpy as np,pickle as pk
p='../game/assets/arms/poses.gd'; t=open(p).read(); a=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).copy()
j=json.loads(re.search(r'"FLOW_1": (\{"start".*?\})',t)[1] if False else re.search(r'^    "FLOW_1": (\{"start".*\}),?$',t,re.M)[1]); r=np.asarray(pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))['FLOW_1'][0]); assert len(r)==j['total']+1
a[j['start']:j['start']+len(r)]=r; t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+base64.b64encode(gzip.compress(a.astype('<i2').tobytes(),9,mtime=0)).decode()+'"',t); D_=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))['FLOW_1']; j2=dict(j); j2['strike']=[round(float(D_[1][h]['g'][1]+D_[2]['d'][h][1]),3) for h in j['hits']]; j2['low']=round(float(r[:j['length'],79].min())/1000,3)
old=re.search(r'^    "FLOW_1": (\{"start".*\}),?$',t,re.M)[1]; new=re.sub(r'"strike": \[[^\]]*\]','"strike": '+json.dumps(j2['strike']),old,count=1); new=re.sub(r'"low": [0-9.]+','"low": '+str(j2['low']),new,count=1); assert t.count(old)==1; t=t.replace(old,new); j=j2   # 刃が当たる高さと足の低さも、新しい動きの値にする
open(p,'w').write(t); print('入れた',j['start'],len(r),{k:j[k] for k in ('hits','cancel','length','low','strike')})
