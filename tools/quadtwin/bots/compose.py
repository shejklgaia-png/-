import sys,glob,subprocess,os
from PIL import Image,ImageDraw,ImageFont
sys.path.insert(0,'/home/claude'); from clips import M,D
F='/home/claude/g/assets/fonts/UDEVGothic-Bold.ttf'; big=ImageFont.truetype(F,40); small=ImageFont.truetype(F,22)
NOTE={'fall':'左の前脚が折れ、砲口が床を突く',1:'狙われた車輪の外側へ避ける',2:'前を持ち上げて首を振るのが合図。2回来て、最後は長い隙',3:'貼り付いた相手をはがす',4:'背後の相手を轢いて離れる',5:'着弾の列が往復する',6:'杭を4拍で打ってから撃つ',7:'装填し直して、もう1発',8:'踏みつけの後、同じ足の杭がもっと広く割る',9:'落ちる間も本体は動ける',10:'後半だけ。外すと杭が抜けない',11:'張り付かれた時、独楽回り2回の次に必ず出す。続けて機銃か主砲'}
out=sys.argv[1]; order=[int(x) for x in sys.argv[2].split(',')] if len(sys.argv)>2 else [11]+list(range(11))+[12]
p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','720x1280','-r','30','-i','-','-c:v','libx264','-crf','23','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart',out],stdin=subprocess.PIPE)
n=0
for i in order:
    m,name,_=M[i]; g=sorted(glob.glob(f'{D}/{i:02d}_g/s_v_*.jpg')); s=sorted(glob.glob(f'{D}/{i:02d}_s/s_v_*.jpg'))
    head=Image.new('RGB',(720,90),(18,24,30)); d=ImageDraw.Draw(head); d.text((20,8),(f'{m}  ' if isinstance(m,int) else '')+name,font=big,fill=(255,255,255)); d.text((22,58),NOTE.get(m,''),font=small,fill=(240,201,138))
    for k in range(min(len(g),len(s))):
        W=Image.new('RGB',(720,1280),(18,24,30)); W.paste(head,(0,0)); W.paste(Image.open(g[k]).convert('RGB').crop((0,70,540,655)).resize((720,780)),(0,90)); W.paste(Image.open(s[k]).convert('RGB').resize((720,405)),(0,875)); p.stdin.write(W.tobytes()); n+=1
p.stdin.close(); p.wait(); print(out,n/30,'s',os.path.getsize(out)/1e6,'MB')
