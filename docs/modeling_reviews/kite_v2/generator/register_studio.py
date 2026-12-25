"""モーションスタジオ(sera-motion)のKITEへ、14技を登録する: python3 studio.py 今のmodel.glb 出力.glb kite_moves.gd [登録日時を引き継ぐ旧.glb]"""
import sys,re,time
import mk,acts,moves
src=open('moves.py').read(); gd=open(sys.argv[3]).read()
TH={'浮遊・斜閃':[.52,-30,0,1],'浮遊・銀弧':[.92,-20,2,1],'浮遊・交差双閃':[1.33,-62,2,1],'前方着地打ち':[1.12,-28,0,1],'変形発進':[1.25,-34,10,1],'低空直線通過':[1.2,-30,6,1],'二方向の折り返し':[2.45,-24,14,1],'着地払い':[1.62,-20,2,1],
'よろけ着地':[.9,-24,2,1],'地上突進':[.95,-58,4,1],'キリモミ・銀鷹':[1.5,-40,2,1],'螺旋上昇から低空突入':[.96,-30,-4,1],'サイドスライド':[1.38,-24,2,1],'天鉤・反転落とし':[.9,-26,0,1],'天鉤・空振り':[1.5,-50,2,1]}
now=int(time.time()*1000); items=[]
def made(f):                           # 登録済みの技は登録日時を引き継ぐ
    import json,struct
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; return {a['name']:a.get('extras',{}).get('createdAt') for a in json.loads(b[20:20+n]).get('animations',[])}
OLD=made(sys.argv[4]) if len(sys.argv)>4 else {}
for i,(n,p) in enumerate(moves.M.items()):
    T=p[-1][0]
    if n=='天鉤・空振り': note='技14がつかめなかった時の続き。手が空を切って前へ流れ、立て直すまで大きな隙をさらす。'
    else:
        why=re.search(r'^# %d %s ── (.+)$'%(i+1,re.escape(n)),src,re.M)[1]
        row=re.search(r'\n    %d: \{(.*?)\n    (?:\d+: \{|\})'%(i+1),gd+'\n    }',re.S)[1] if i<13 else re.search(r'\n    14: \{(.*?)\n\}',gd,re.S)[1]
        h=re.search(r'"hit": \[(.*?)\],\s*"(?:pass|ring|grab)',row,re.S)[1]; hs=[(float(a),float(b)) for a,b in re.findall(r'\[(\d+\.\d+), (\d+\.\d+), \[\[',h)]
        for k in ('ring','grab'):
            m=re.search(r'"%s": \[(\d+\.\d+), (\d+\.\d+)'%k,row)
            if m: hs=[(float(m[1]),float(m[1])+.05)] if k=='ring' else [(float(m[1]),2.20)]
        note=f'KITEの技 {i+1}/14。{why}。予備 {hs[0][0]:.1f}秒、攻撃 {hs[-1][1]-hs[0][0]:.1f}秒、後隙 {T-hs[-1][1]:.1f}秒。'
    print(n,round(T,2),note); items.append((n,acts.act(n,p),{'label':n,'note':note,'createdAt':OLD.get(n) or now+i,'thumb':TH[n]}))
mk.embed(sys.argv[1],sys.argv[2],items); mk.check(items)
