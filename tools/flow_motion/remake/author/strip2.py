"""通し撮影の連続写真: strip2.py 出力 名前 コマ,コマ,… [名前 コマ,…]"""
import sys; from PIL import Image,ImageDraw
O='/home/user/flowwork/out/pg/'; W=250; H=217; A=sys.argv[2:]; R_=[]
for n,T in zip(A[::2],A[1::2]):
    for v,b in (('game',(200,60,1080,824)),('left',(10,60,710,667))): R_.append((n,v,b,[int(x) for x in T.split(',')]))
s=Image.new('RGB',(W*max(len(r[3]) for r in R_),H*len(R_)))
for j,(n,v,b,T) in enumerate(R_):
    for k,t in enumerate(T):
        try: i=Image.open(f'{O}{n}_{v}/{t:04d}.jpg').crop(b).resize((W,H))
        except FileNotFoundError: continue
        ImageDraw.Draw(i).text((6,4),f'{t}',fill='yellow',font_size=20); s.paste(i,(k*W,j*H))
s.save(sys.argv[1]); print(s.size)
