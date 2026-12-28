"""技をコマ送りで並べる: strip.py 表 出力 大きさ 列 カメラ 技:コマ数 ..."""
import sys,view
src,out,S,N,cams=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),sys.argv[5].split(',')
F,C=view.table('../out/poses_now.gd'); o=[]
if src.endswith('.pkl'):
    import pickle as pk; D=pk.load(open(src,'rb'))
else: F,C=view.table(src); D=None
for a in sys.argv[6:]:
    n,*z=a.split(':'); c=C[n]; e=int(z[0]) if z else c['cancel']; b=int(z[1]) if len(z)>1 else 0
    r=D[n][0] if D else F[c['start']:c['start']+c['total']+1]
    f=sorted(set([b+round(i*(e-b)/(N-1)) for i in range(N)])); 
    for h in c['hits']:
        if b<=h<=e: f[min(range(len(f)),key=lambda i:abs(f[i]-h))]=h
    for cam in cams:
        q=[view.label(view.draw(r[t],cam,S,dist=7.4),f'{n.split("_",1)[1]} {t}'+('*' if t in c['hits'] else '')) for t in f]; q+=[q[-1]]*(N-len(q)); o+=q
view.sheet(o,N,out)
