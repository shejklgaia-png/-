#!/bin/bash
# k2.sh NAME times [size] [cy] : build + contact sheets
export KOUT=/tmp/boss_kit/out/tmp_$5.glb; cd /tmp/boss_kit/kit; python3 kite2_clips.py $1 && python3 - "$@" <<'P'
import sys, film
from kite2_clips import S, SP
a=sys.argv+['']*6; n=[k for k in S.clips if k.replace('-loop','')==a[1]][0]; T=S.clips[n][1]
q=a[2]; ts=[float(x) for x in q.split(',')] if ',' in q else [T*i/(int(q)-1) for i in range(int(q))]
S.show(n, ts, f'{SP}/out/k_{a[5] or "a"}.png', ['side','q'], size=float(a[3] or 9), px=230, cols=len(ts) if len(ts)<9 else -(-len(ts)//2), c=(0,float(a[4] or 2.4),0), stand=None, follow=True)
P
