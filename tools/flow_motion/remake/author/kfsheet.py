"""決めポーズの一覧。引数=今回直したポーズの名前(「直した」の印を付ける)"""
import sys
from PIL import Image,ImageDraw,ImageFont
O='/home/user/flowwork/out/kf/'; F=lambda z:ImageFont.truetype('/usr/share/fonts/opentype/ipafont-gothic/ipagp.ttf',z); new=sys.argv[2:]
R=[('wind','1 振りかぶり　30コマ目','刀身を自機の手前に横たえて、静かに待つ'),('out','2 振り出し　39コマ目','体が先に回り、剣は後ろに残る。左ひじは深く曲げる'),('hit','3 当たり　42コマ目','胸の前へ右腕を伸ばす。左ひじは深く曲げ、柄は胴体の手前'),('mid','4 左下を通る　47コマ目','左手だけで流す。手のひらは下。剣先は床から離す'),('A','5 止め　55〜72コマ目','左腕と刃を1本に伸ばし、体の左後ろで止める')]
TAG=dict(x.split('=') for x in new)
W,H,L=520,452,96; s=Image.new('RGB',(W*3+16,(H+L)*len(R)+64),(27,33,43)); d=ImageDraw.Draw(s)
for j,t in enumerate(('ゲーム画面','横から','近くから')): d.text((j*(W+8)+14,16),t,font=F(32),fill=(195,204,216))
B=dict(game=(230,150,850,689),left=(150,90,1050,872),hand=(0,70,1080,1009))
for k,(n,a,b) in enumerate(R):
    y=64+k*(H+L); d.text((14,y+8),a,font=F(38),fill='white'); d.text((14,y+54),b,font=F(29),fill=(195,204,216))
    if n in TAG: x=14+d.textlength(a,font=F(38))+18; d.rounded_rectangle((x,y+8,x+118,y+48),8,fill=(255,196,60)); d.text((x+14,y+13),TAG[n],font=F(30),fill=(27,33,43))
    for j,v in enumerate(B): s.paste(Image.open(f'{O}{n}_{v}.png').convert('RGB').crop(B[v]).resize((W,H),Image.LANCZOS),(j*(W+8),y+L))
s.save(sys.argv[1]); print(s.size)
