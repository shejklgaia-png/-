import re,subprocess,glob
S=[0,40,80,120]; L=open('seg/120.log').read(); mv=[(float(a),n) for a,n in re.findall(r'MOVE ([\d.]+) \d+ (\S+) 間',L)]
end=float(re.search(r'END \d+ t ([\d.]+)',L).group(1))
NUM={'轢き突撃':1,'折り返し突撃':2,'独楽回り':3,'後進轢き':4,'追い掃射':5,'杭撃ち':6,'二連杭撃ち':7,'杭踏み':8,'六連ロケット':9,'跳び杭':10,'反動跳び':11}
f=lambda t:'%d:%02d:%05.2f'%(t//3600,t%3600//60,t%60)
o=['[Script Info]','PlayResX: 540','PlayResY: 1170','[V4+ Styles]','Format: Name,Fontname,Fontsize,PrimaryColour,OutlineColour,BackColour,Bold,BorderStyle,Outline,Shadow,Alignment,MarginL,MarginR,MarginV','Style: A,UDEV Gothic,30,&H00FFFFFF,&H00201810,&H00000000,1,1,2,0,2,10,10,60','[Events]','Format: Layer,Start,End,Style,Text']
for i,(t,n) in enumerate(mv):
    if n=='待機': continue
    e=mv[i+1][0] if i+1<len(mv) else end
    o.append(f'Dialogue: 0,{f(t)},{f(e)},A,{(str(NUM[n])+"  ") if n in NUM else ""}{n}')
open('seg/cap.ass','w').write('\n'.join(o))
inp=sum([['-i',f'seg/{a}.avi'] for a in S],[]); fc=''
for k,a in enumerate(S):
    b=a+40 if k<3 else end
    fc+=f'[{k}:v]trim=start_frame={a*30+1}:end_frame={int(b*30)+1},setpts=PTS-STARTPTS[v{k}];[{k}:a]atrim={a+1/30}:{b+1/30},asetpts=PTS-STARTPTS[a{k}];'
fc+=''.join(f'[v{k}][a{k}]' for k in range(4))+"concat=n=4:v=1:a=1[v][a];[v]ass=seg/cap.ass:fontsdir=/home/claude/g/assets/fonts[w]"
subprocess.run(['ffmpeg','-y','-loglevel','error']+inp+['-filter_complex',fc,'-map','[w]','-map','[a]','-c:v','libx264','-b:v','1200k','-maxrate','2200k','-bufsize','4400k','-preset','veryfast','-pix_fmt','yuv420p','-c:a','aac','-b:a','96k','-movflags','+faststart','full.mp4'],check=True)
