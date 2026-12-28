#!/bin/bash
# FLOW_1 だけ解いて測る: b1.sh 出力名
cd /home/user/flowwork/author; export OPENBLAS_NUM_THREADS=1 DRAFT=1 NECK=115 HTURN=125
python3 - "$1" <<'P'
import sys,flow,pickle as pk,resid
n,r,i,c=flow.run('FLOW_1'); pk.dump({'FLOW_1':(r,i,c)},open(f'../out/{sys.argv[1]}.pkl','wb')); print('傾け%.0f度'%max(q['om'] for q in i),'体との重なり',resid.resid(n,r,i,c)); flow.report({n:(r,i,c)})
P
