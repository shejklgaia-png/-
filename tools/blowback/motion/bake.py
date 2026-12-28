import json,gzip,base64,numpy as np
from rig import J
A=json.load(open(__import__('sys').argv[1] if len(__import__('sys').argv)>1 else 'anim.json')); N=list(A); raw=b''; counts=[];rows=[]
for n in N:
    prev=None
    for f in A[n]['frames']:
        r=[]
        for i,j in enumerate(J):
            q=np.array(f['rot'][j]); 
            if prev is not None and q@prev[i]<0: q=-q
            r.append(q)
        prev=r; rows.append(np.r_[np.clip(np.round(np.array(r).ravel()*32767),-32767,32767),np.round(np.array(f['w'][:2])*10000),0].astype('<i2'))
    counts.append(len(A[n]['frames']))
raw=np.array(rows).tobytes(); d=base64.b64encode(gzip.compress(raw,9,mtime=0)).decode()
fl=lambda v:"["+",".join(("%.4f"%x).rstrip('0').rstrip('.') for x in v)+"]"
open(__import__('sys').argv[2],'w').write('''extends RefCounted
## tools/blowback/ の道具が作る表。手で直さない。
## 60分の1秒ごとに、19関節の回転(int16)と、腰のずれ(0.1mm、左右と上下)。
const BONES := %s
const COUNTS := %s
const SIZE := %d
## 機体のいちばん低い所が、床からどれだけ浮くか(m)
const CLEAR := [%s,
    %s,
    %s]
## 足が床に着いているコマ [着き始め, 着き終わり, 離れ始め, 離れ終わり]
const PLANT := %s
## この表が足の位置を決めた時の、飛ばされる距離(m)
const REACH := %s
## ひざが床に着くコマ
const KNEE := %s
## 宙にいる間は、腰の高さを表のとおりにする。床に着くコマ
const AIR := %s
## 飛ばされる距離のうち、どこまで進んだか(0〜1)
const TRAVEL := [%s,
    %s,
    %s]
const DATA := "%s"
'''%(json.dumps(J),counts,len(raw),*[fl(A[n]['clear']) for n in N],json.dumps([A[n]['plant'] for n in N]),[round(A[n]['reach'],3) for n in N],[A[n]['knee'] for n in N],[A[n]['air'] for n in N],*[fl(np.array(A[n]['travel'])/A[n]['travel'][-1]) for n in N],d)); print(len(raw),len(d))
