"""分けて録った1戦をつなぎ、技の番号と名前を下に出す。python3 join.py grey|green 部品の置き場 録った時に渡した終わりの秒 出力.mp4"""
import re, subprocess, sys, os
kind, W, plan, out = sys.argv[1], sys.argv[2], float(sys.argv[3]), sys.argv[4]; N = 4
NAMES = {'grey': '横殴り 叩きつけ 突き撃ち 挟み潰し 腹落とし 横滑り当て 地走り弾 顎機銃 回し殴り', 'green': '挟み掃射 回り込み撃ち 稲妻砲 すれ違い払い 砲塔回し撃ち 三点砲 突き放し 排熱 過熱乱れ撃ち'}[kind].split()
L = open(f"{W}/{N-1}.txt").read(); end = float(re.search(r"END \d+ t ([\d.]+)", L).group(1))   # 録ると録った時に渡した終わりの秒が少し変わるので、録った記録から読む
cut = [round((plan + .2) * i / N, 2) for i in range(N + 1)]; cut[-1] = end
mv = [(float(a), n) for a, n in re.findall(r'MOVE ([\d.]+) \d+ (\S+) +hp', L) if n in NAMES]
f = lambda t: '%d:%02d:%05.2f' % (t // 3600, t % 3600 // 60, t % 60)
o = ['[Script Info]', 'PlayResX: 540', 'PlayResY: 1170', '[V4+ Styles]', 'Format: Name,Fontname,Fontsize,PrimaryColour,OutlineColour,BackColour,Bold,BorderStyle,Outline,Shadow,Alignment,MarginL,MarginR,MarginV', 'Style: A,UDEV Gothic,30,&H00FFFFFF,&H00201810,&H00000000,1,1,2,0,2,10,10,60', '[Events]', 'Format: Layer,Start,End,Style,Text']
for i, (t, n) in enumerate(mv): o.append(f'Dialogue: 0,{f(t)},{f(mv[i + 1][0] if i + 1 < len(mv) else min(end, t + 5))},A,{NAMES.index(n) + 1}  {n}')
open(f'{W}/cap.ass', 'w').write('\n'.join(o)); inp = sum([['-i', f'{W}/{i}.avi'] for i in range(N)], []); fc = ''
for k in range(N): a, b = cut[k], cut[k + 1]; fc += f'[{k}:v]trim=start_frame={round(a * 30) + 1}:end_frame={round(b * 30) + 1},setpts=PTS-STARTPTS[v{k}];[{k}:a]atrim={a + 1/30}:{b + 1/30},asetpts=PTS-STARTPTS[a{k}];'
fc += ''.join(f'[v{k}][a{k}]' for k in range(N)) + f"concat=n={N}:v=1:a=1[v][a];[v]ass={W}/cap.ass:fontsdir={os.environ.get('SERA_GAME', '.')}/assets/fonts[w]"
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error'] + inp + ['-filter_complex', fc, '-map', '[w]', '-map', '[a]', '-c:v', 'libx264', '-b:v', '1200k', '-maxrate', '2200k', '-bufsize', '4400k', '-preset', 'veryfast', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '96k', '-movflags', '+faststart', out], check=True)
print(out, round(os.path.getsize(out) / 1e6, 1), 'MB', len(mv), '技')
