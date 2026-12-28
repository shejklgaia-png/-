"""前の版と並べた動画: cmpmov.py 出力.mp4 名前:前の名前:見出し:ゆっくりの始め-終わり …
上=後ろ(ゲームのカメラ) 下=左横、左=今のゲーム 右=新しい動き。ふつうの速さ1回 → 1/4の速さ1回"""
import sys,os,subprocess as sp; from multiprocessing import Pool; from PIL import Image,ImageDraw,ImageFont
PG='/home/user/flowwork/out/pg/'; F=lambda s:ImageFont.truetype('/usr/share/fonts/opentype/ipafont-gothic/ipagp.ttf',s); S=540; HB=64
def cell(a):
    n,o,lab,t,slow,p=a; im=Image.new('RGB',(S*2,HB+S*2),(24,26,30)); d=ImageDraw.Draw(im)
    for x,m in ((0,o),(1,n)):
        for y,c in ((0,'game'),(1,'left')):
            q=f'{PG}{m}_{c}/{t:04d}.jpg'
            if not os.path.exists(q): q=PG+f'{m}_{c}/'+sorted(os.listdir(PG+f'{m}_{c}'))[-1]
            p_=Image.open(q).convert('RGB'); p_=p_.crop((270,150,890,770)) if c=='game' and lab!='溜め斬り' else p_   # 後ろからは機体を大きく
            im.paste(p_.resize((S,S),Image.LANCZOS),(x*S,HB+y*S))
        d.rectangle((x*S+8,HB+8,x*S+(170 if x==0 else 128),HB+46),fill=(24,26,30)); d.text((x*S+16,HB+13),('今のゲーム','新しい')[x],font=F(27),fill=(235,235,235) if x==0 else (120,220,255))
    d.text((16,14),lab,font=F(34),fill='white'); d.text((S*2-250,18),'ゆっくり 1/4' if slow else 'ふつうの速さ',font=F(28),fill=(255,210,90) if slow else (190,190,190))
    d.line((S,HB,S,HB+S*2),fill=(24,26,30),width=4); d.line((0,HB+S,S*2,HB+S),fill=(24,26,30),width=4); im.save(p,quality=93)
if __name__=='__main__':
    out=sys.argv[1]; T=PG+'cmp_'+os.path.basename(out).split('.')[0]+'/'; os.makedirs(T,exist_ok=True); [os.remove(T+f) for f in os.listdir(T) if f.endswith('.jpg')]
    J=[]; k=0; L=[]
    for g in sys.argv[2:]:
        n,o,lab,r=g.split(':'); a,b=map(int,r.split('-')); N=len(os.listdir(PG+n+'_game'))
        for t,rep,sl in [(t,1,0) for t in range(4,N)]+[(t,4,1) for t in range(a,min(b,N))]:
            p=f'{T}{k:05d}.jpg'; k+=1; J.append((n,o,lab,t,sl,p)); L.append(f"file '{p}'\nduration {rep/60:.6f}\n")
    with Pool(int(os.environ.get('NP','2'))) as po: po.map(cell,J,8)
    open(T+'l.txt','w').write(''.join(L)); sp.run(['/usr/local/bin/ffmpeg','-y','-v','error','-f','concat','-safe','0','-i',T+'l.txt','-vf','fps=60,format=yuv420p','-c:v','libx264','-crf','21','-preset','fast','-movflags','+faststart',out],check=True)
    print(out,round(sum(float(x.split()[-1]) for x in L),1),'秒',os.path.getsize(out)//1024,'KB')
