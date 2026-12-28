#!/bin/bash
# 解いてある結果から、ゲームに入れる表を作り直し、この写し(本体)に入っている表と同じかを見る。rebuild.sh  (約20秒)
set -e; cd "$(dirname "$0")"; export DRAFT=1; G=../game/assets
mkdir -p ../out/shipped; cp $G/arms/poses.gd ../out/shipped/arms.gd; cp $G/wr05/poses.gd ../out/shipped/wr05.gd; cp $G/wr05/fingers.gd ../out/shipped/fingers.gd
cp ../out/poses_before.gd $G/arms/poses.gd; bash putall.sh > ../out/putall.log; python3 normal2.py ../game > ../out/normal2.log
python3 - <<'P'
import base64,re,numpy as np
o=open('../out/fingers_before.gd').read(); D=np.frombuffer(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',o)[1]),'<i2').reshape(-1,210)
d=np.array([D[0]]+[D[min(i+1,40)] for i in range(148)]); open('../game/assets/wr05/fingers.gd','w').write(re.sub(r'"[^"]+"',lambda m:'"'+base64.b64encode(d.tobytes()).decode()+'"',o,count=1))
for a,b in (('arms/poses','arms'),('wr05/poses','wr05'),('wr05/fingers','fingers')): print(a,'同じ' if open(f'../game/assets/{a}.gd').read()==open(f'../out/shipped/{b}.gd').read() else '違う')
P
