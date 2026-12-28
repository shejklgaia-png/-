#!/bin/bash
# 1つか2つの技だけを解いて描く: try.sh FLOW_1 "0:73:4" back,left 出力
cd "$(dirname "$0")"; export OPENBLAS_NUM_THREADS=1 DRAFT=1
T=$1 python3 - <<'P'
import sys, flow_n as flow; sys.modules["flow"]=flow; import resid,os,pickle as pk,numpy as np
o=os.environ['T'].split(',')
def one(k): n,r,i,c=flow.run(k); return n,r,i,c,resid.resid(n,r,i,c)
R_=flow.pmap(one,o); D={n:(r,i,c) for n,r,i,c,_ in R_}; pk.dump(D,open('../out/tryn.pkl','wb'))
for n,r,i,c,x in R_:
    f=flow.CL[n][1]; d=np.array([q['d'] for q in i]); v=np.degrees(np.arccos(np.clip((d[1:]*d[:-1]).sum(1),-1,1))); a=np.abs(np.diff(v)); L=f['cancel']
    print(n,'傾け%.0f@%d'%max((q['om'],t) for t,q in enumerate(i)),'重なり',x,'| 剣の速さ 山%.0f@%d 変化%.0f'%(v[:L].max(),v[:L].argmax(),a[:L].max())); print('  ',' '.join('%d'%x for x in v[:L]))
flow.report(D)
P
