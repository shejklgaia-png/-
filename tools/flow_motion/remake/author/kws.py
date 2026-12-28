"""残りの技の決めポーズの一覧(技ごとに1枚)。右端に、見比べる元の基本の振りを並べる"""
from PIL import Image,ImageDraw,ImageFont
import sys
O='/home/user/flowwork/out/kf/'; F=lambda z:ImageFont.truetype('/usr/share/fonts/opentype/ipafont-gothic/ipagp.ttf',z)
W,H,L,G=560,420,104,8; REF=dict(wind='振りかぶり',out='振り出し',hit='当たり',mid='左下',A='止め')
S=[('1_kiriage','切り上げ（上フリック）　右下 → 左上',[
 ('u0','振りかぶり','剣を低く、自機の手前に横たえる','wind'),('u1','当たり','右肩を前へ出し、体を起こしながら斬る。柄が顔に当たるので、左ひじは伸ばす','hit'),('u2','止め','左手だけで持ち、左後ろの上へ振り抜く','A')]),
 ('2_migi2ren','右2連（右フリック）　左上 → 右下、1回転、左下 → 右上',[
 ('r0','振りかぶり','左右を入れ替えた形。剣は右向きに横たわる','wind'),('r1','1撃目の当たり','左上から右下へ。右腕は伸ばす','hit'),('r2','1撃目の後','右手だけで右下へ流し、そのまま体ごと1回転','mid'),
 ('r3','2撃目の振り出し','体が先に回り、剣は左後ろに残る','out'),('r4','2撃目の当たり','左下から右上へ、横寄りの斜め','hit'),('r5','止め','右手だけで持ち、右後ろの上へ振り抜く','A')]),
 ('3_hidari2ren','左2連（左フリック）　右上 → 左下、1回転、右下 → 左上',[
 ('hit','1撃目','基本の振り（袈裟斬り）とまったく同じ','hit'),('s3','2撃目の振り出し','体が先に回り、剣は右後ろに残る','out'),('u1','2撃目の当たり','切り上げと同じ形','hit'),('u2','止め','切り上げと同じ形','A')]),
 ('4_tame','溜め → 溜め斬り（下フリック）　縦寄りの斜め',[
 ('c0','溜め','担ぎから肩の上へ浮かせ、刃を上にして静かに待つ','wind'),('c1','振り出し','剣を高く起こしてから落とす','out'),('c2','当たり','基本の振りより縦に近い斜め','hit'),('c3','止め','腰をもっと落とし、もっと後ろまで振り抜く','A')]),
 ('5_yokonagi','横なぎ（ヘヴィとノーマルの2段目）　左 → 右',[
 ('r0','振りかぶり','右2連の1撃目と同じ形','wind'),('h1','当たり','横に近い斜め。右腕は伸ばす','hit'),('h2','止め','右手だけで持ち、右後ろで止める。基本の振りの左右を入れ替えた形','A')])]
B=dict(game=(235,140,1005,717),left=(110,180,1070,900))
for f,t,rows in S:
    s=Image.new('RGB',(W*3+G*2,132+(H+L)*len(rows)),(27,33,43)); d=ImageDraw.Draw(s); d.text((14,14),t,font=F(42),fill='white')
    for j,x in enumerate(('ゲーム画面','横から','基本の振り（見比べる元）')): d.text((j*(W+G)+14,82),x,font=F(32),fill=(255,206,96) if j==2 else (195,204,216))
    for k,(n,a,b,r) in enumerate(rows):
        y=132+k*(H+L); d.text((14,y+8),f'{k+1} {a}',font=F(38),fill='white'); d.text((14,y+56),b,font=F(31),fill=(195,204,216)); assert d.textlength(b,font=F(31))<W*3-20,b
        for j,(m,v) in enumerate(((n,'game'),(n,'left'),(r,'left'))):
            im=Image.open(f'{O}{m}_{v}.png').convert('RGB').crop(B[v]).resize((W,H),Image.LANCZOS); im=im if j<2 else Image.blend(im,Image.new('RGB',im.size,(27,33,43)),.3); s.paste(im,(j*(W+G),y+L))
        d.text((2*(W+G)+12,y+L+8),REF[r],font=F(28),fill=(255,206,96))
    p=f'/tmp/claude-0/s/293457622661/scratchpad/pose_{f}.jpg'; s.save(p,quality=90); print(p,s.size)
