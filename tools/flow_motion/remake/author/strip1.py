"""通し再生の連続写真: strip1.py 名前 コマ,コマ,…"""
import sys; from PIL import Image,ImageDraw
n=sys.argv[1]; T=[int(x) for x in sys.argv[2].split(',')]; O='/home/user/flowwork/out/pg/'; W=300; per=8; R_=(len(T)+per-1)//per; s=Image.new('RGB',(per*W,R_*2*260))
for k,t in enumerate(T):
    for j,(v,b) in enumerate((('game',(290,130,990,737)),('left',(10,60,710,667)))):
        i=Image.open(f'{O}{n}_{v}/{t:04d}.jpg').crop(b).resize((W,260)); ImageDraw.Draw(i).text((6,4),f'{t-20}',fill='yellow',font_size=22); s.paste(i,(k%per*W,(k//per*2+j)*260))
s.save('/tmp/claude-0/s/293457622661/scratchpad/strip.png'); print(s.size)
