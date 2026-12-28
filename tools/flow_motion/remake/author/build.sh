#!/bin/bash
# フロウの動きを作る。全部で約4分。ONLY=FLOW_1,FLOW_M のように書くと、その技だけ解き直す(前の結果に混ぜる)
cd "$(dirname "$0")"; export OPENBLAS_NUM_THREADS=1; mkdir -p ../out
python3 - <<'P' || exit 1
import flow,resid,os,pickle as pk
def one(k): n,r,i,c=flow.run(k); return n,r,i,c,resid.resid(n,r,i,c)
o=os.environ['ONLY'].split(',') if os.environ.get('ONLY') else list(flow.CL)
R_=flow.pmap(one,o); D=pk.load(open('../out/r24.pkl','rb')) if o!=list(flow.CL) else {}
D.update({n:(r,i,c) for n,r,i,c,_ in R_}); N=D.pop('NORMAL_S',None); N and pk.dump({'NORMAL_S':N},open('../out/r5.pkl','wb')); pk.dump(D,open('../out/r24.pkl','wb'))   # ノーマルは put5.py が別の表へ入れる
for n,r,i,c,x in R_: print(n,'傾け%.0f度'%max(q['om'] for q in i),'体との重なり',x)
P
python3 share.py > ../out/share.txt && USE=../out/r24s.pkl OUT=../out/poses_new.gd python3 flow.py > ../out/report.txt && python3 put.py ../out/poses_new.gd ../game/assets/arms/poses.gd
